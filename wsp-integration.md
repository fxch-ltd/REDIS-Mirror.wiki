# WSP Integration Guide for Redis Mirror

This document provides a comprehensive step-by-step guide for Wallet Service Providers (WSPs) to integrate with the Redis Mirror standard. It covers implementation details, code patterns, testing procedures, and operational considerations.

## Integration Overview

Integrating a WSP with Redis Mirror involves several key components:

```mermaid
flowchart TD
    subgraph "WSP Systems"
        UI[User Interface]
        VAULT[Vault Management]
        ASSET[Asset Management]
        SETTLEMENT[Settlement System]
    end
    
    subgraph "Redis Mirror Components"
        ADAPTER[Redis Adapter]
        PLEDGE[Pledge Manager]
        SETTLEMENT_MGR[Settlement Manager]
    end
    
    UI -->|"Pledge Requests"| PLEDGE
    PLEDGE -->|"Vault Operations"| VAULT
    PLEDGE -->|"Publish Events"| ADAPTER
    ADAPTER -->|"Exchange Responses"| PLEDGE
    SETTLEMENT -->|"Settlement Operations"| SETTLEMENT_MGR
    SETTLEMENT_MGR -->|"Asset Transfers"| ASSET
    SETTLEMENT_MGR -->|"Publish Events"| ADAPTER
```

*Figure 1: WSP integration components*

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
        PROC[Event Processor]
    end
    
    REDIS[Redis] -->|"Stream Events"| STREAM_READER
    STREAM_READER -->|"Process"| PROC
    PROC -->|"Actions"| WSP[WSP Systems]
    WSP -->|"Responses"| PROC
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
    def __init__(self, redis_client, pledge_manager, settlement_manager):
        self.redis_client = redis_client
        self.pledge_manager = pledge_manager
        self.settlement_manager = settlement_manager
        self.running = False
        self.consumer_name = f"wsp-{int(time.time())}"
        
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
        response_stream = "mirror:credit:response"
        group_name = "wsp-group"
        
        try:
            self.redis_client.xgroup_create(response_stream, group_name, id='0', mkstream=True)
        except redis.exceptions.ResponseError as e:
            # Group already exists
            if "BUSYGROUP" not in str(e):
                raise
        
        while self.running:
            try:
                # Read from stream as a consumer group
                streams = {response_stream: '>'}  # '>' means only new messages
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
            if stream_name == "mirror:credit:response":
                self._process_credit_response(message_data)
            elif "settlement" in stream_name:
                self._process_settlement_report(message_data)
        except Exception as e:
            print(f"Error processing event: {e}")
    
    def _process_credit_response(self, message_data):
        """Process a credit response event."""
        custodian = message_data.get('custodian')
        request_id = message_data.get('request_id')
        uid = message_data.get('uid')
        status = message_data.get('status')
        
        # Process through pledge manager
        success = status == "accepted"
        self.pledge_manager.handle_pledge_response(custodian, uid, request_id, success)
    
    def _process_settlement_report(self, message_data):
        """Process a Settlement Obligations report event."""
        # Extract settlement report data
        report = json.loads(message_data.get('report', '{}'))
        
        # Process through settlement manager
        self.settlement_manager.process_settlement_report(report)
    
    def publish_credit_request(self, custodian, user_id, asset, amount, ci):
        """Publish a credit request to the credit request stream."""
        request = {
            "custodian": custodian,
            "request_id": f"req-{int(time.time())}-{user_id}",
            "uid": user_id,
            "timestamp": str(int(time.time())),
            "asset": asset,
            "c_change": f"+{amount}" if amount > 0 else f"{amount}",
            "ci": str(ci),
            "chain": "n/a",  # Optional for Level 0
            "address": "n/a"  # Optional for Level 0
        }
        
        # Add to credit request stream
        self.redis_client.xadd(
            "mirror:credit:request",
            request
        )
        
        return request["request_id"]
```

### Step 3: Implement Pledge Manager

The Pledge Manager handles user pledge requests and vault operations:

```mermaid
flowchart TD
    UI[User Interface] -->|"Pledge Request"| PLEDGE[Pledge Manager]
    PLEDGE -->|"Validate"| USER[User Permissions]
    PLEDGE -->|"Lock Assets"| VAULT[Vault Manager]
    PLEDGE -->|"Publish Request"| ADAPTER[Redis Adapter]
    ADAPTER -->|"Exchange Response"| PLEDGE
    PLEDGE -->|"Update Status"| UI
```

*Figure 3: Pledge Manager workflow*

#### Python Implementation Example

```python
# Pledge Manager implementation
from decimal import Decimal
import time
from enum import Enum

class PledgeStatus(Enum):
    PENDING = "pending"
    CONFIRMED = "confirmed"
    REJECTED = "rejected"

class PledgeResult:
    def __init__(self, success, status, pledge_id=None, message=None):
        self.success = success
        self.status = status
        self.pledge_id = pledge_id
        self.message = message
    
    @classmethod
    def pending(cls, pledge_id):
        return cls(True, PledgeStatus.PENDING, pledge_id)
    
    @classmethod
    def failure(cls, message):
        return cls(False, None, None, message)

class PledgeManager:
    def __init__(self, vault_manager, permission_service, redis_adapter, pledge_repository):
        self.vault_manager = vault_manager
        self.permission_service = permission_service
        self.redis_adapter = redis_adapter
        self.pledge_repository = pledge_repository
    
    def process_pledge_request(self, user_id, asset, amount):
        """
        Process a pledge request from a user.
        
        Args:
            user_id: User ID
            asset: Asset ID
            amount: Amount to pledge
            
        Returns:
            PledgeResult: Result of the pledge request
        """
        # Check user permissions
        if not self.permission_service.can_pledge(user_id, asset, amount):
            print(f"User {user_id} not permitted to pledge {amount} {asset}")
            return PledgeResult.failure("Insufficient permissions")
        
        try:
            # Get custodian ID for this WSP
            custodian_id = self._get_custodian_id()
            
            # Lock assets in vault
            locked = self.vault_manager.lock_assets(user_id, asset, amount)
            
            if not locked:
                print(f"Failed to lock assets for user {user_id} {amount} {asset}")
                return PledgeResult.failure("Failed to lock assets")
            
            # Create pledge record
            pledge = {
                "id": f"pledge-{int(time.time())}-{user_id}",
                "user_id": user_id,
                "asset": asset,
                "amount": str(amount),
                "status": PledgeStatus.PENDING.value,
                "timestamp": str(int(time.time()))
            }
            
            self.pledge_repository.save(pledge)
            
            # Calculate current CI
            current_ci = self._calculate_current_ci(user_id, asset)
            new_ci = current_ci + amount
            
            # Publish pledge request
            request_id = self.redis_adapter.publish_credit_request(
                custodian_id, user_id, asset, amount, new_ci
            )
            
            # Update pledge with request ID
            pledge["request_id"] = request_id
            self.pledge_repository.save(pledge)
            
            print(f"Processed pledge request: {user_id} {amount} {asset}")
            return PledgeResult.pending(pledge["id"])
        except Exception as e:
            print(f"Error processing pledge request: {e}")
            return PledgeResult.failure("Internal error")
    
    def handle_pledge_response(self, custodian_id, user_id, request_id, success):
        """
        Handle a pledge response from the exchange.
        
        Args:
            custodian_id: Custodian ID
            user_id: User ID
            request_id: Request ID
            success: Whether the pledge was successful
        """
        try:
            # Find pending pledge
            pending_pledges = self.pledge_repository.find_by_user_id_and_request_id(
                user_id, request_id
            )
            
            if not pending_pledges:
                print(f"No pending pledge found for user {user_id} and request {request_id}")
                return
            
            pledge = pending_pledges[0]
            
            if success:
                # Update pledge status
                pledge["status"] = PledgeStatus.CONFIRMED.value
                self.pledge_repository.save(pledge)
                
                print(f"Pledge confirmed: {user_id} {pledge['amount']} {pledge['asset']}")
            else:
                # Unlock assets
                self.vault_manager.unlock_assets(
                    user_id, 
                    pledge["asset"], 
                    Decimal(pledge["amount"])
                )
                
                # Update pledge status
                pledge["status"] = PledgeStatus.REJECTED.value
                self.pledge_repository.save(pledge)
                
                print(f"Pledge rejected: {user_id} {pledge['amount']} {pledge['asset']}")
        except Exception as e:
            print(f"Error handling pledge response: {e}")
    
    def _get_custodian_id(self):
        """Get the custodian ID for this WSP."""
        # In a real implementation, this would be configured
        return "wsp1"
    
    def _calculate_current_ci(self, user_id, asset):
        """Calculate the current CI for a user and asset."""
        # In a real implementation, this would query the CI repository
        return Decimal("0")
```

### Step 4: Implement Vault Manager

The Vault Manager handles secure storage of assets in dedicated pledge vaults:

```mermaid
flowchart TD
    PLEDGE[Pledge Manager] -->|"Lock Assets"| VAULT[Vault Manager]
    VAULT -->|"Create/Use"| PLEDGE_VAULT[Pledge Vault]
    VAULT -->|"Transfer"| USER_WALLET[User Wallet]
    VAULT -->|"Apply"| POLICY[Lobster Basket Policy]
```

*Figure 4: Vault Manager workflow*

#### Python Implementation Example

```python
# Vault Manager implementation
from decimal import Decimal

class VaultManager:
    def __init__(self, wallet_service, vault_repository, policy_service):
        self.wallet_service = wallet_service
        self.vault_repository = vault_repository
        self.policy_service = policy_service
    
    def lock_assets(self, user_id, asset, amount):
        """
        Lock assets in a pledge vault.
        
        Args:
            user_id: User ID
            asset: Asset ID
            amount: Amount to lock
            
        Returns:
            bool: True if successful, False otherwise
        """
        try:
            # Get or create pledge vault
            pledge_vault = self._get_or_create_pledge_vault(user_id)
            
            # Check if user has sufficient balance
            user_balance = self.wallet_service.get_balance(user_id, asset)
            
            if user_balance < amount:
                print(f"Insufficient balance: {user_id} {amount} {asset}")
                return False
            
            # Transfer assets to pledge vault
            transferred = self.wallet_service.transfer(
                user_id, pledge_vault["id"], asset, amount
            )
            
            if not transferred:
                print(f"Failed to transfer assets to pledge vault: {user_id} {amount} {asset}")
                return False
            
            # Apply lobster basket policy
            self.policy_service.apply_lobster_basket_policy(pledge_vault["id"])
            
            print(f"Locked assets in pledge vault: {user_id} {amount} {asset}")
            return True
        except Exception as e:
            print(f"Error locking assets: {e}")
            return False
    
    def unlock_assets(self, user_id, asset, amount):
        """
        Unlock assets from a pledge vault.
        
        Args:
            user_id: User ID
            asset: Asset ID
            amount: Amount to unlock
            
        Returns:
            bool: True if successful, False otherwise
        """
        try:
            # Get pledge vault
            pledge_vault = self._get_pledge_vault(user_id)
            
            if not pledge_vault:
                print(f"No pledge vault found for user {user_id}")
                return False
            
            # Transfer assets back to user wallet
            transferred = self.wallet_service.transfer(
                pledge_vault["id"], user_id, asset, amount
            )
            
            if not transferred:
                print(f"Failed to transfer assets from pledge vault: {user_id} {amount} {asset}")
                return False
            
            print(f"Unlocked assets from pledge vault: {user_id} {amount} {asset}")
            return True
        except Exception as e:
            print(f"Error unlocking assets: {e}")
            return False
    
    def _get_or_create_pledge_vault(self, user_id):
        """Get or create a pledge vault for a user."""
        vault = self._get_pledge_vault(user_id)
        
        if vault:
            return vault
        
        # Create new vault
        vault = {
            "id": f"pledge-vault-{user_id}",
            "user_id": user_id,
            "type": "pledge",
            "created_at": str(int(time.time()))
        }
        
        self.vault_repository.save(vault)
        return vault
    
    def _get_pledge_vault(self, user_id):
        """Get a pledge vault for a user."""
        return self.vault_repository.find_by_user_id_and_type(user_id, "pledge")
```

### Step 5: Implement Settlement Manager

The Settlement Manager handles the settlement process at the end of the day:

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    participant User
    
    Exchange->>User: Send Settlement Obligations report via email
    Exchange->>Redis: Publish settlement completion (XADD)
    WSP->>User: Notify settlement initiated
    
    WSP->>Exchange: Transfer BOUGHT assets to funding
    Exchange->>Exchange: Update funding balances
    WSP->>User: Withdraw BOUGHT assets to exit address
    
    WSP->>Exchange: Deposit SOLD assets to funding
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark entries as settled
    
    Exchange->>Redis: Publish settlement completion (XADD)
    Redis->>WSP: Forward settlement completion
    WSP->>User: Notify settlement completed
```

*Figure 5: Settlement process sequence*

#### Python Implementation Example

```python
# Settlement Manager implementation
from decimal import Decimal
import time
from enum import Enum

class SettlementStatus(Enum):
    INITIATED = "initiated"
    IN_PROGRESS = "in_progress"
    COMPLETED = "completed"
    FAILED = "failed"

class SettlementManager:
    def __init__(self, vault_manager, exchange_service, notification_service, settlement_repository):
        self.vault_manager = vault_manager
        self.exchange_service = exchange_service
        self.notification_service = notification_service
        self.settlement_repository = settlement_repository
    
    def process_settlement_report(self, report):
        """
        Process a settlement report from the exchange.
        
        Args:
            report: Settlement report data
        """
        try:
            # Create settlement record
            settlement = {
                "id": f"settlement-{int(time.time())}",
                "custodian_id": report["custodian_id"],
                "settlement_date": report["settlement_date"],
                "status": SettlementStatus.INITIATED.value,
                "timestamp": str(int(time.time()))
            }
            
            self.settlement_repository.save(settlement)
            
            # Process each user's positions
            for user_id, positions in report["positions"].items():
                # Notify user
                self.notification_service.notify_settlement_initiated(user_id, positions)
                
                # Process bought and sold assets
                self._process_user_settlement(user_id, positions)
            
            # Update settlement status
            settlement["status"] = SettlementStatus.COMPLETED.value
            self.settlement_repository.save(settlement)
            
            print(f"Settlement completed: {report['custodian_id']}")
        except Exception as e:
            print(f"Error processing settlement report: {e}")
    
    def _process_user_settlement(self, user_id, positions):
        """
        Process settlement for a single user.
        
        Args:
            user_id: User ID
            positions: User's positions
        """
        try:
            # Process each asset position
            for asset, amount_str in positions.items():
                amount = Decimal(amount_str)
                
                if amount > 0:
                    # User bought this asset - transfer to funding and withdraw
                    self._process_bought_asset(user_id, asset, amount)
                elif amount < 0:
                    # User sold this asset - deposit to exchange
                    self._process_sold_asset(user_id, asset, abs(amount))
        except Exception as e:
            print(f"Error processing user settlement: {e}")
    
    def _process_bought_asset(self, user_id, asset, amount):
        """Process a bought asset during settlement."""
        # Transfer to exchange funding account
        self.exchange_service.transfer_to_funding(user_id, asset, amount)
        
        # Withdraw to user's exit address
        exit_address = self._get_user_exit_address(user_id, asset)
        self.exchange_service.withdraw(user_id, asset, amount, exit_address)
    
    def _process_sold_asset(self, user_id, asset, amount):
        """Process a sold asset during settlement."""
        # Get assets from pledge vault
        pledge_vault = self.vault_manager._get_pledge_vault(user_id)
        
        # Deposit to exchange
        self.exchange_service.deposit(user_id, asset, amount)
    
    def _get_user_exit_address(self, user_id, asset):
        """Get a user's exit address for an asset."""
        # In a real implementation, this would query the user's preferences
        return f"exit-address-{user_id}-{asset}"
```

## Testing and Validation

### Unit Testing

Create comprehensive unit tests for each component:

```python
# Pledge Manager unit test example
import unittest
from unittest.mock import Mock, patch
from decimal import Decimal

class TestPledgeManager(unittest.TestCase):
    def setUp(self):
        self.vault_manager = Mock()
        self.permission_service = Mock()
        self.redis_adapter = Mock()
        self.pledge_repository = Mock()
        self.pledge_manager = PledgeManager(
            self.vault_manager,
            self.permission_service,
            self.redis_adapter,
            self.pledge_repository
        )
    
    def test_process_pledge_request_success(self):
        # Arrange
        user_id = "user1"
        asset = "BTC"
        amount = Decimal("1.0")
        
        self.permission_service.can_pledge.return_value = True
        self.vault_manager.lock_assets.return_value = True
        self.redis_adapter.publish_credit_request.return_value = "req123"
        
        # Act
        result = self.pledge_manager.process_pledge_request(user_id, asset, amount)
        
        # Assert
        self.assertTrue(result.success)
        self.assertEqual(result.status, PledgeStatus.PENDING)
        self.pledge_repository.save.assert_called()
        self.redis_adapter.publish_credit_request.assert_called_once()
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
        
        # Create mock managers
        self.pledge_manager = Mock()
        self.settlement_manager = Mock()
        
        # Create Redis adapter
        self.adapter = RedisAdapter(
            self.redis_client, 
            self.pledge_manager, 
            self.settlement_manager
        )
        
        # Start adapter
        self.adapter.start()
    
    def tearDown(self):
        # Stop adapter
        self.adapter.stop()
    
    def test_credit_response_processing(self):
        # Arrange
        custodian = "wsp1"
        request_id = "req123"
        uid = "user1"
        status = "accepted"
        
        # Act - Add message to credit response stream
        self.redis_client.xadd(
            "mirror:credit:response",
            {
                "custodian": custodian,
                "request_id": request_id,
                "uid": uid,
                "timestamp": str(int(time.time())),
                "status": status
            }
        )
        
        # Wait for processing
        time.sleep(1)
        
        # Assert - Check pledge manager was called
        self.pledge_manager.handle_pledge_response.assert_called_once_with(
            custodian, uid, request_id, True
        )
```

## Operational Considerations

### Monitoring

Implement comprehensive monitoring for the Redis Mirror integration:

1. **Key Metrics to Monitor**:
   - Pledge request rate and success/failure ratio
   - Vault operation success/failure ratio
   - Settlement process status
   - Redis connection pool utilization
   - Event processing latency

2. **Alerting**:
   - Settlement failures
   - High pledge rejection rates
   - Redis connection issues
   - Vault operation failures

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

1. **Vault Security**:
   - Implement "lobster basket" policy for pledge vaults
   - Ensure proper access controls for vault operations
   - Implement multi-signature requirements for high-value operations

2. **Data Protection**:
   - Encrypt sensitive data in transit
   - Implement proper access controls
   - Audit all pledge and settlement operations

## Implementation Checklist

Use this checklist to ensure a complete implementation:

- [ ] Set up Redis client with proper connection pooling
- [ ] Implement Redis Adapter for stream reading and writing
- [ ] Implement Pledge Manager for user pledge requests
- [ ] Implement Vault Manager for secure asset storage
- [ ] Implement Settlement Manager for end-of-day settlement
- [ ] Implement User Interface for pledge management
- [ ] Set up comprehensive monitoring and alerting
- [ ] Implement robust error handling and retry mechanisms
- [ ] Conduct thorough testing (unit, integration, end-to-end)
- [ ] Document integration points and operational procedures

## Summary

Integrating a WSP with Redis Mirror involves several key components:
- Redis client for communication
- Redis Adapter for stream event handling
- Pledge Manager for user pledge requests
- Vault Manager for secure asset storage
- Settlement Manager for end-of-day settlement

By following this guide, WSPs can implement a robust integration with the Redis Mirror standard, enabling off-exchange trading capabilities for their users.

---

**Next:**
- Architecture - Learn about the overall system architecture
- Redis Configuration - Learn about Redis setup requirements
