# Exchange Integration Guide for Redis Mirror

This document provides a comprehensive step-by-step guide for exchanges to integrate with the Redis Mirror standard. It covers implementation details, code patterns, testing procedures, and operational considerations.

## Integration Overview

Integrating an exchange with Redis Mirror involves several key components:

```mermaid
flowchart TD
    subgraph "Exchange Systems"
        ACCOUNT[Account System]
        TRADING[Trading System]
        RISK[Risk Management]
        SETTLEMENT[Settlement System]
    end
    
    subgraph "Redis Mirror Components"
        ADAPTER[Redis Adapter]
        CREDIT[Credit Manager]
        RECONCILIATION[Reconciliation Engine]
    end
    
    ADAPTER -->|"Pledge Events"| CREDIT
    CREDIT -->|"Credit Updates"| ACCOUNT
    ACCOUNT -->|"Balance Updates"| TRADING
    TRADING -->|"Trading Activity"| SETTLEMENT
    SETTLEMENT -->|"Settlement Data"| RECONCILIATION
    RECONCILIATION -->|"Reconciliation Results"| SETTLEMENT
    SETTLEMENT -->|"Settlement Status"| ADAPTER
```

*Figure 1: Exchange integration components*

## Integration Steps

### Step 1: Set Up Redis Client

First, establish a connection to the Redis infrastructure. Below are examples in different programming languages:

#### Python Example

```python
# Redis client setup using redis-py
import redis
from redis.sentinel import Sentinel

class RedisMirrorClient:
    def __init__(self, host, port, password, use_sentinel=False, sentinel_hosts=None):
        if use_sentinel and sentinel_hosts:
            self.sentinel = Sentinel(sentinel_hosts, socket_timeout=0.5)
            self.redis = self.sentinel.master_for(
                'mymaster', 
                socket_timeout=0.5,
                password=password
            )
        else:
            self.redis = redis.Redis(
                host=host,
                port=port,
                password=password,
                decode_responses=True,
                socket_timeout=5,
                socket_keepalive=True,
                socket_connect_timeout=10,
                health_check_interval=30
            )
    
    def get_connection(self):
        return self.redis
```

#### Go Example

```go
// Redis client setup using go-redis
package redis

import (
    "github.com/go-redis/redis/v8"
    "context"
    "time"
)

type RedisMirrorClient struct {
    client *redis.Client
    ctx    context.Context
}

func NewRedisMirrorClient(host string, port int, password string) *RedisMirrorClient {
    ctx := context.Background()
    
    client := redis.NewClient(&redis.Options{
        Addr:         fmt.Sprintf("%s:%d", host, port),
        Password:     password,
        DB:           0,
        DialTimeout:  10 * time.Second,
        ReadTimeout:  5 * time.Second,
        WriteTimeout: 5 * time.Second,
        PoolSize:     10,
        MinIdleConns: 5,
    })
    
    return &RedisMirrorClient{
        client: client,
        ctx:    ctx,
    }
}

func (c *RedisMirrorClient) GetConnection() *redis.Client {
    return c.client
}
```

### Step 2: Implement Redis Adapter

The Redis Adapter is responsible for handling communication with the Redis layer:

```mermaid
flowchart LR
    subgraph "Redis Adapter"
        STREAM_READER[Stream Reader]
        STREAM_WRITER[Stream Writer]
        CI_READER[CI Reader]
        PROC[Event Processor]
    end
    
    REDIS[Redis] -->|"Stream Events"| STREAM_READER
    REDIS -->|"CI Values"| CI_READER
    STREAM_READER -->|"Process"| PROC
    CI_READER -->|"Provide"| PROC
    PROC -->|"Actions"| EXCHANGE[Exchange Systems]
    EXCHANGE -->|"Responses"| PROC
    PROC -->|"Publish"| STREAM_WRITER
    STREAM_WRITER -->|"Stream Events"| REDIS
```

*Figure 2: Redis Adapter architecture*

#### Python Implementation Example

```python
# Redis Adapter implementation
import json
import threading
import time
from decimal import Decimal

class RedisAdapter:
    def __init__(self, redis_client, credit_manager):
        self.redis_client = redis_client
        self.credit_manager = credit_manager
        self.running = False
        self.consumer_name = f"exchange-{int(time.time())}"
        
    def start(self):
        """Start the Redis adapter."""
        self.running = True
        # Start stream reader thread
        self.reader_thread = threading.Thread(target=self._read_streams)
        self.reader_thread.daemon = True
        self.reader_thread.start()
        
    def stop(self):
        """Stop the Redis adapter."""
        self.running = False
        self.reader_thread.join(timeout=5.0)
        
    def _read_streams(self):
        """Read from Redis streams."""
        # Create consumer group if it doesn't exist
        stream_name = "mirror:credit:request"
        group_name = "exchange-group"
        
        try:
            self.redis_client.xgroup_create(stream_name, group_name, id='0', mkstream=True)
        except redis.exceptions.ResponseError as e:
            # Group already exists
            if "BUSYGROUP" not in str(e):
                raise
        
        while self.running:
            try:
                # Read from stream as a consumer group
                streams = {stream_name: '>'}  # '>' means only new messages
                messages = self.redis_client.xreadgroup(
                    group_name, 
                    self.consumer_name, 
                    streams, 
                    count=10, 
                    block=2000  # 2 seconds
                )
                
                # Process messages
                for stream_data in messages:
                    stream_name = stream_data[0]
                    for message_id, message_data in stream_data[1]:
                        self._process_event(stream_name, message_id, message_data)
                        
                        # Acknowledge the message
                        self.redis_client.xack(stream_name, group_name, message_id)
                        
            except Exception as e:
                print(f"Error reading from stream: {e}")
                time.sleep(1)  # Avoid tight loop on error
    
    def _process_event(self, stream_name, message_id, message_data):
        """Process an event from a stream."""
        try:
            if stream_name == "mirror:credit:request":
                self._process_credit_request(message_data)
        except Exception as e:
            print(f"Error processing event: {e}")
    
    def _process_credit_request(self, message_data):
        """Process a credit request event."""
        custodian = message_data.get('custodian')
        request_id = message_data.get('request_id')
        uid = message_data.get('uid')
        asset = message_data.get('asset')
        c_change = message_data.get('c_change')
        ci = message_data.get('ci')
        
        # Convert to appropriate types
        amount = Decimal(c_change)
        
        # Process through credit manager
        success = self.credit_manager.process_credit_request(
            custodian=custodian,
            user_id=uid,
            asset=asset,
            amount=amount,
            ci=Decimal(ci)
        )
        
        # Publish response
        self.publish_credit_response(
            custodian=custodian,
            request_id=request_id,
            uid=uid,
            asset=asset,
            c_change=c_change,
            ci=ci,
            status="accepted" if success else "rejected",
            reject_reason="" if success else "insufficient funds or credit limit exceeded"
        )
    
    def publish_credit_response(self, custodian, request_id, uid, asset, c_change, ci, status, reject_reason):
        """Publish a credit response to the credit response stream."""
        response = {
            "custodian": custodian,
            "request_id": request_id,
            "uid": uid,
            "timestamp": str(int(time.time())),
            "asset": asset,
            "c_change": c_change,
            "ci": ci,
            "status": status,
            "reject_reason": reject_reason
        }
        
        # Add to credit response stream
        self.redis_client.xadd(
            "mirror:credit:response",
            response
        )
        
    def read_credit_inventory(self, user_id, asset):
        """
        Read Credit Inventory (CI) values from Redis.
        
        Args:
            user_id: User ID
            asset: Asset ID
            
        Returns:
            Decimal: The current CI value, or 0 if not found
        """
        ci_key = f"CI:{user_id}:{asset}"
        ci_data = self.redis_client.hgetall(ci_key)
        
        if not ci_data or 'amount' not in ci_data:
            return Decimal('0')
            
        return Decimal(ci_data['amount'])
```

### Step 3: Implement Credit Manager

The Credit Manager handles credit inventory and processes pledge requests:

```mermaid
flowchart TD
    ADAPTER[Redis Adapter] -->|"Credit Request"| CREDIT[Credit Manager]
    ADAPTER -->|"Read CI Values"| CREDIT
    CREDIT -->|"Validate"| LIMITS[Credit Limits]
    CREDIT -->|"Record"| INVENTORY[Credit Inventory]
    CREDIT -->|"Update"| ACCOUNT[Account System]
    CREDIT -->|"Response"| ADAPTER
```

*Figure 3: Credit Manager workflow*

#### Python Implementation Example

```python
# Credit Manager implementation
from decimal import Decimal
import time

class CreditManager:
    def __init__(self, account_service, inventory_repository, limit_service, redis_adapter):
        self.account_service = account_service
        self.inventory_repository = inventory_repository
        self.limit_service = limit_service
        self.redis_adapter = redis_adapter
    
    def process_credit_request(self, custodian, user_id, asset, amount, ci):
        """
        Process a credit request.
        
        Args:
            custodian: Custodian ID
            user_id: User ID
            asset: Asset ID
            amount: Amount to change (positive for increase, negative for decrease)
            ci: Total CI after change
            
        Returns:
            bool: True if successful, False otherwise
        """
        # Check if request is within limits
        if not self.limit_service.check_limit(custodian, asset, amount):
            print(f"Credit request exceeds limit: {custodian} {asset} {amount}")
            return False
        
        try:
            # Record in credit inventory
            inventory = {
                "custodian_id": custodian,
                "user_id": user_id,
                "asset_id": asset,
                "amount": str(amount),
                "ci": str(ci),
                "timestamp": str(int(time.time()))
            }
            
            self.inventory_repository.save(inventory)
            
            # Credit user account if amount is positive, debit if negative
            if amount > 0:
                self.account_service.credit_account(user_id, asset, amount)
            else:
                self.account_service.debit_account(user_id, asset, abs(amount))
            
            print(f"Processed credit request: {custodian} {user_id} {asset} {amount}")
            return True
        except Exception as e:
            print(f"Error processing credit request: {e}")
            return False
            
    def get_credit_inventory(self, user_id, asset):
        """
        Get the current Credit Inventory value for a user and asset.
        
        Args:
            user_id: User ID
            asset: Asset ID
            
        Returns:
            Decimal: The current CI value
        """
        return self.redis_adapter.read_credit_inventory(user_id, asset)
```

### Step 4: Implement Account Integration

Integrate with the exchange's account system to credit and debit user accounts:

```mermaid
flowchart TD
    CREDIT[Credit Manager] -->|"Credit Request"| ACCOUNT[Account Service]
    CREDIT -->|"Read CI Values"| ACCOUNT
    ACCOUNT -->|"Update"| DB[Account Database]
    ACCOUNT -->|"Notify"| TRADING[Trading System]
```

*Figure 4: Account integration workflow*

#### Python Implementation Example

```python
# Account Service integration
from decimal import Decimal
import time

class AccountService:
    def __init__(self, account_repository, ledger_service, event_publisher):
        self.account_repository = account_repository
        self.ledger_service = ledger_service
        self.event_publisher = event_publisher
    
    def credit_account(self, user_id, asset, amount):
        """
        Credit a user account.
        
        Args:
            user_id: User ID
            asset: Asset ID
            amount: Amount to credit
        """
        # Get or create account
        account = self.account_repository.find_by_user_id_and_asset(user_id, asset)
        if not account:
            account = {
                "user_id": user_id,
                "asset": asset,
                "balance": "0"
            }
        
        # Update balance
        current_balance = Decimal(account["balance"])
        new_balance = current_balance + amount
        account["balance"] = str(new_balance)
        
        # Save account
        self.account_repository.save(account)
        
        # Record in ledger
        ledger_entry = {
            "user_id": user_id,
            "asset": asset,
            "amount": str(amount),
            "type": "CREDIT",
            "source": "PLEDGE",
            "timestamp": str(int(time.time()))
        }
        self.ledger_service.record_entry(ledger_entry)
        
        # Publish event
        self.event_publisher.publish_balance_change(user_id, asset, amount)
    
    def debit_account(self, user_id, asset, amount):
        """
        Debit a user account.
        
        Args:
            user_id: User ID
            asset: Asset ID
            amount: Amount to debit
        
        Raises:
            InsufficientFundsError: If the account has insufficient funds
        """
        # Get account
        account = self.account_repository.find_by_user_id_and_asset(user_id, asset)
        if not account:
            raise InsufficientFundsError(f"Account not found: {user_id} {asset}")
        
        # Check balance
        current_balance = Decimal(account["balance"])
        if current_balance < amount:
            raise InsufficientFundsError(f"Insufficient funds: {current_balance} < {amount}")
        
        # Update balance
        new_balance = current_balance - amount
        account["balance"] = str(new_balance)
        
        # Save account
        self.account_repository.save(account)
        
        # Record in ledger
        ledger_entry = {
            "user_id": user_id,
            "asset": asset,
            "amount": str(-amount),  # Negative for debit
            "type": "DEBIT",
            "source": "UNPLEDGE",
            "timestamp": str(int(time.time()))
        }
        self.ledger_service.record_entry(ledger_entry)
        
        # Publish event
        self.event_publisher.publish_balance_change(user_id, asset, -amount)
```

### Step 5: Implement Settlement Process

The settlement process reconciles trading activity at the end of the day:

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    
    Exchange->>Exchange: Generate settlement report
    Exchange->>Redis: Publish settlement report (XADD)
    Redis->>WSP: Forward settlement report
    
    WSP->>Exchange: Transfer BOUGHT assets
    Exchange->>Exchange: Update funding balances
    
    WSP->>Exchange: Deposit SOLD assets
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark entries as settled
    
    Exchange->>Redis: Publish settlement completion (XADD)
    Redis->>WSP: Forward settlement completion
```

*Figure 5: Settlement process sequence*

#### Python Implementation Example

```python
# Settlement Service implementation
import json
import time
from collections import defaultdict
from decimal import Decimal

class SettlementService:
    def __init__(self, account_service, credit_manager, ledger_service, redis_client):
        self.account_service = account_service
        self.credit_manager = credit_manager
        self.ledger_service = ledger_service
        self.redis_client = redis_client
    
    def generate_settlement_report(self, custodian_id, settlement_date):
        """
        Generate a settlement report for a custodian.
        
        Args:
            custodian_id: Custodian ID
            settlement_date: Settlement date (YYYY-MM-DD)
        """
        # Get all unsettled ledger entries for the custodian
        entries = self.ledger_service.find_unsettled_entries_by_custodian_and_date(
            custodian_id, settlement_date
        )
        
        # Group by user and asset
        net_positions = defaultdict(lambda: defaultdict(Decimal))
        
        for entry in entries:
            user_id = entry["user_id"]
            asset = entry["asset"]
            amount = Decimal(entry["amount"])
            
            net_positions[user_id][asset] += amount
        
        # Create settlement report
        report = {
            "custodian_id": custodian_id,
            "settlement_date": settlement_date,
            "timestamp": str(int(time.time())),
            "positions": {
                user_id: {
                    asset: str(amount)
                    for asset, amount in assets.items()
                }
                for user_id, assets in net_positions.items()
            }
        }
        
        # Publish settlement report to stream
        self.publish_settlement_report(custodian_id, report)
    
    def publish_settlement_report(self, custodian_id, report):
        """
        Publish a settlement report to the settlement stream.
        
        Args:
            custodian_id: Custodian ID
            report: Settlement report
        """
        # Convert report to string fields for Redis stream
        stream_data = {
            "custodian_id": custodian_id,
            "settlement_date": report["settlement_date"],
            "timestamp": report["timestamp"],
            "report": json.dumps(report)
        }
        
        # Add to settlement stream
        self.redis_client.xadd(
            f"settlement:{custodian_id}",
            stream_data
        )
```

### Step 6: Implement Reconciliation Engine

The reconciliation engine verifies that all settlements are complete:

```mermaid
flowchart TD
    SETTLEMENT[Settlement Service] -->|"Settlement Data"| RECONCILIATION[Reconciliation Engine]
    RECONCILIATION -->|"Query"| INVENTORY[Credit Inventory]
    RECONCILIATION -->|"Query"| LEDGER[Ledger Entries]
    RECONCILIATION -->|"Verify"| CHECK{[assets - credits] >= 0}
    CHECK -->|"Yes"| COMPLETE[Mark Complete]
    CHECK -->|"No"| ALERT[Generate Alert]
```

*Figure 6: Reconciliation engine workflow*

## Testing and Validation

### Unit Testing

Create comprehensive unit tests for each component:

```python
# Credit Manager unit test example
import unittest
from unittest.mock import Mock, patch
from decimal import Decimal

class TestCreditManager(unittest.TestCase):
    def setUp(self):
        self.account_service = Mock()
        self.inventory_repository = Mock()
        self.limit_service = Mock()
        self.redis_adapter = Mock()
        self.credit_manager = CreditManager(
            self.account_service,
            self.inventory_repository,
            self.limit_service,
            self.redis_adapter
        )
    
    def test_process_credit_request_success(self):
        # Arrange
        custodian = "custodian1"
        user_id = "user1"
        asset = "BTC"
        amount = Decimal("1.0")
        ci = Decimal("1.0")
        
        self.limit_service.check_limit.return_value = True
        
        # Act
        result = self.credit_manager.process_credit_request(
            custodian, user_id, asset, amount, ci
        )
        
        # Assert
        self.assertTrue(result)
        self.inventory_repository.save.assert_called_once()
        self.account_service.credit_account.assert_called_once_with(
            user_id, asset, amount
        )
        
    def test_get_credit_inventory(self):
        # Arrange
        user_id = "user1"
        asset = "BTC"
        expected_ci = Decimal("5.0")
        
        self.redis_adapter.read_credit_inventory.return_value = expected_ci
        
        # Act
        result = self.credit_manager.get_credit_inventory(user_id, asset)
        
        # Assert
        self.assertEqual(result, expected_ci)
        self.redis_adapter.read_credit_inventory.assert_called_once_with(user_id, asset)
```

### Integration Testing

Test the integration between components:

```python
# Redis Adapter integration test example
import unittest
import time
import redis
import threading
from unittest.mock import Mock

class TestRedisAdapter(unittest.TestCase):
    def setUp(self):
        # Connect to Redis
        self.redis_client = redis.Redis(
            host='localhost',
            port=6379,
            decode_responses=True
        )
        
        # Clear test streams
        self.redis_client.delete("mirror:credit:request")
        self.redis_client.delete("mirror:credit:response")
        
        # Create mock credit manager
        self.credit_manager = Mock()
        self.credit_manager.process_credit_request.return_value = True
        
        # Create Redis adapter
        self.adapter = RedisAdapter(self.redis_client, self.credit_manager)
        
        # Start adapter
        self.adapter.start()
    
    def tearDown(self):
        # Stop adapter
        self.adapter.stop()
    
    def test_credit_request_processing(self):
        # Arrange
        custodian = "custodian1"
        request_id = "req123"
        uid = "user1"
        asset = "BTC"
        c_change = "+1.0"
        ci = "1.0"
        
        # Act - Add message to credit request stream
        self.redis_client.xadd(
            "mirror:credit:request",
            {
                "custodian": custodian,
                "request_id": request_id,
                "uid": uid,
                "timestamp": str(int(time.time())),
                "asset": asset,
                "c_change": c_change,
                "ci": ci
            }
        )
        
        # Wait for processing
        time.sleep(1)
        
        # Assert - Check credit manager was called
        self.credit_manager.process_credit_request.assert_called_once()
        
        # Check response was published
        responses = self.redis_client.xread(
            {"mirror:credit:response": "0-0"},
            count=1
        )
        
        self.assertEqual(len(responses), 1)
        self.assertEqual(len(responses[0][1]), 1)
        
        response_data = responses[0][1][0][1]
        self.assertEqual(response_data["custodian"], custodian)
        self.assertEqual(response_data["request_id"], request_id)
        self.assertEqual(response_data["uid"], uid)
        self.assertEqual(response_data["asset"], asset)
        self.assertEqual(response_data["status"], "accepted")
        
    def test_read_credit_inventory(self):
        # Arrange
        user_id = "user1"
        asset = "BTC"
        amount = "5.0"
        
        # Set up test data in Redis
        ci_key = f"CI:{user_id}:{asset}"
        self.redis_client.hset(ci_key, "amount", amount)
        self.redis_client.hset(ci_key, "timestamp", str(int(time.time())))
        
        # Act
        result = self.adapter.read_credit_inventory(user_id, asset)
        
        # Assert
        self.assertEqual(result, Decimal(amount))
```

## Operational Considerations

### Monitoring

Implement comprehensive monitoring for the Redis Mirror integration:

1. **Key Metrics to Monitor**:
   - Credit request rate and success/failure ratio
   - Settlement request rate and success/failure ratio
   - Credit inventory levels
   - Redis connection pool utilization
   - Event processing latency

2. **Alerting**:
   - Settlement reconciliation failures
   - High credit request rejection rates
   - Redis connection issues
   - Event processing delays

### Error Handling

Implement robust error handling:

1. **Retry Mechanisms**:
   - Implement exponential backoff for Redis connection issues
   - Use circuit breakers for persistent failures
   - Queue failed operations for retry

2. **Logging**:
   - Log all Redis Mirror events with appropriate context
   - Include correlation IDs for tracing
   - Log performance metrics for monitoring

### Security Considerations

Ensure secure implementation:

1. **Authentication**:
   - Use strong Redis authentication
   - Implement proper credential management
   - Rotate credentials regularly

2. **Data Protection**:
   - Encrypt sensitive data in transit
   - Implement proper access controls
   - Audit all credit operations

## Implementation Checklist

Use this checklist to ensure a complete implementation:

- [ ] Set up Redis client with proper connection pooling
- [ ] Implement Redis Adapter for stream reading and writing
- [ ] Implement Redis Adapter for reading CI values
- [ ] Implement Credit Manager for credit request processing
- [ ] Integrate with Account System for balance updates
- [ ] Implement Settlement Service for end-of-day reconciliation
- [ ] Implement Reconciliation Engine for settlement verification
- [ ] Set up comprehensive monitoring and alerting
- [ ] Implement robust error handling and retry mechanisms
- [ ] Conduct thorough testing (unit, integration, end-to-end)
- [ ] Document integration points and operational procedures

## Troubleshooting

### Common Issues

1. **Redis Connection Issues**:
   - Check network connectivity
   - Verify Redis credentials
   - Ensure proper connection pool configuration

2. **Event Processing Failures**:
   - Check event format and schema
   - Verify handler implementation
   - Check for database connectivity issues

3. **Settlement Reconciliation Failures**:
   - Verify credit inventory records
   - Check ledger entries for accuracy
   - Ensure proper settlement timing

## Summary

Integrating an exchange with Redis Mirror involves several key components:
- Redis client for communication
- Redis Adapter for stream event handling and reading CI values
- Credit Manager for credit request processing
- Account integration for balance updates
- Settlement Service for end-of-day reconciliation
- Reconciliation Engine for verification

By following this guide, exchanges can implement a robust integration with the Redis Mirror standard, enabling off-exchange trading capabilities for their users.

---

**Next:**
- WSP Integration - Step-by-step integration guide for WSPs
