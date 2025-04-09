# Redis Mirror API Reference

This document provides a comprehensive reference for the Redis Mirror API. It covers the various Redis key patterns, stream operations, and data formats used in the REDIS Mirror system.

## API Overview

REDIS Mirror provides several APIs for different components of the system:

1. **Redis Stream API**: Used for event sourcing and processing
2. **Credit Inventory API**: Used for tracking pledged assets and obligations
3. **Settlement API**: Used for settlement processes

```mermaid
flowchart TD
    CLIENT[Client Application] -->|"Interact With"| API[Redis Mirror API]
    
    API -->|"Type"| STREAM[Redis Stream API]
    API -->|"Type"| CI[Credit Inventory API]
    API -->|"Type"| SETTLEMENT[Settlement API]
    
    STREAM -->|"Used For"| EVENTS[Event Processing]
    CI -->|"Used For"| TRACKING[Asset Tracking]
    SETTLEMENT -->|"Used For"| PROCESS[Settlement Process]
```

*Figure 1: API overview*

## Redis Stream API

The Redis Stream API is the primary mechanism for event sourcing and processing in the REDIS Mirror system (Credit Request and Credit Response).

### Stream Structure

Redis Streams follow a standardised naming convention:

```
mirror:{operation}:{type}
```

Where:
- `{operation}` is the type of operation (e.g., credit, settlement)
- `{type}` is the type of message (e.g., request, response)

### Common Streams

| Stream | Description | Producer | Consumer |
|--------|-------------|----------|----------|
| `mirror:credit:request` | Credit change requests | WSP | Exchange |
| `mirror:credit:response` | Credit change responses | Exchange | WSP |
| `mirror:settlement:individual:response` | Individual settlement responses | Exchange | WSP |
| `mirror:settlement:batch:response` | Batch settlement responses | Exchange | WSP |

### Message Format

Messages added to Redis Streams have field-value pairs that represent the event data:

```
timestamp {timestamp} event_type {event_type} field1 {value1} field2 {value2} ...
```

### Credit Request Event

**Stream**: `mirror:credit:request`

**Event Fields**:

```json
{
  "custodian": "ledger",
  "request_id": "12h456k89",
  "uid": "295478",
  "timestamp": "1723629590",
  "asset": "usdt",
  "c_change": "+20000",
  "ci": "120000",
  "chain": "Ethereum",
  "address": "12btB5jnZii5seBtuAVYCmD2f3n4nKGZEv"
}
```

### Credit Response Event

**Stream**: `mirror:credit:response`

**Event Fields**:

```json
{
  "custodian": "ledger",
  "request_id": "12h456k89",
  "uid": "295478",
  "timestamp": "1723643156",
  "asset": "usdt",
  "c_change": "+20000",
  "ci": "120000",
  "status": "accepted",
  "reject_reason": "n.a."
}
```

### Settlement Individual Response Event

**Stream**: `mirror:settlement:individual:response`

**Event Fields**:

```json
{
  "settlement_id": "settlement-20250404-user123",
  "timestamp": "1712243800",
  "reference_id": "original-settlement-request-id",
  "user_id": "user123",
  "status": "completed",
  "assets_settled": [
    {"asset": "BTC", "expected": "0.5", "actual": "0.5", "status": "settled"},
    {"asset": "ETH", "expected": "10.0", "actual": "10.0", "status": "settled"},
    {"asset": "USDT", "expected": "67500.00", "actual": "67500.00", "status": "settled"}
  ],
  "discrepancies": []
}
```

### Settlement Batch Response Event

**Stream**: `mirror:settlement:batch:response`

**Event Fields**:

```json
{
  "batch_id": "settlement-batch-20250404",
  "timestamp": "1712253600",
  "settlement_date": "2025-04-04",
  "total_settlements": "15",
  "status": "completed",
  "summary": {
    "assets_settled": [
      {"asset": "BTC", "total_amount": "25.5"},
      {"asset": "ETH", "total_amount": "150.0"},
      {"asset": "USDT", "total_amount": "1250000.0"}
    ],
    "discrepancies": [
      {"settlement_id": "settlement-20250404-user456", "asset": "ETH", "expected": "10.0", "actual": "9.8", "reason": "fee deduction"}
    ]
  }
}
```

### Implementation Example

#### Publishing a Credit Request

```python
# Python example of publishing a credit request
from sdk_ce.redis_mirror_core import RedisConnectionManager, Configuration, ConfigurationProfile
from sdk_ce.redis_mirror_wsp import CreditRequestManager

# Load configuration
config = ConfigurationProfile.development()

# Create connection manager
connection_manager = RedisConnectionManager(
    wsp_config=config.get_wsp_redis_config(),
    replica_config=config.get_replica_config()
)

# Create credit request manager
custodian_id = "ledger"
manager = CreditRequestManager(
    connection_manager,
    custodian_id,
    response_timeout=30,
    auto_start_processor=True
)

# Request credit increase
user_id = "user123"
asset = "BTC"
amount = 10.0
ci = 10.0  # Total CI after increase
chain = "Bitcoin"
address = "bc1q..."

# Create and send request
request = manager.create_credit_request(
    user_id=user_id,
    asset=asset,
    amount=amount,
    ci=ci,
    chain=chain,
    address=address
)

# Send without waiting for response
manager.send_credit_request(request, wait_for_response=False)
```

#### Processing Credit Responses

```python
# Python example of processing credit responses
from sdk_ce.redis_mirror_core import RedisConnectionManager, Configuration, ConfigurationProfile
from sdk_ce.redis_mirror_wsp import CreditRequestManager

# Define response callback
def credit_response_callback(request):
    """
    Callback function for credit responses.
    
    Args:
        request: Updated credit request
    """
    if request.is_accepted():
        print(f"Credit request accepted: {request}")
    elif request.is_rejected():
        print(f"Credit request rejected: {request}, reason: {request.reject_reason}")
    elif request.is_timeout():
        print(f"Credit request timed out: {request}")
    else:
        print(f"Credit request status updated: {request}")

# Load configuration
config = ConfigurationProfile.development()

# Create connection manager
connection_manager = RedisConnectionManager(
    wsp_config=config.get_wsp_redis_config(),
    replica_config=config.get_replica_config()
)

# Create credit request manager
custodian_id = "ledger"
manager = CreditRequestManager(
    connection_manager,
    custodian_id,
    response_timeout=30,
    auto_start_processor=True
)

# Add response callback
manager.add_response_callback(credit_response_callback)

# Start processing responses
# The manager will automatically process responses in the background
```

## Credit Inventory API

The Credit Inventory (CI) API is used for tracking pledged assets and obligations in the Redis Mirror system.

### Key Structure

Credit Inventory keys follow a standardized naming convention:

```
CI:{user_id}:{asset}
```

Where:
- `{user_id}` is the user identifier
- `{asset}` is the asset identifier (e.g., BTC, ETH, USDT)

### Key Operations

Credit Inventory keys are Redis Hash structures with the following fields:

| Field | Description |
|-------|-------------|
| `timestamp` | Timestamp of the last update |
| `amount` | Amount of the asset |

### Implementation Example

```python
# Python example of working with Credit Inventory
import redis
import time

# Connect to Redis
redis_client = redis.Redis(host='localhost', port=6379, db=0)

# Generate a Credit Inventory key
def generate_ci_key(user_id, asset):
    return f"CI:{user_id}:{asset}"

# Set Credit Inventory
def set_credit_inventory(user_id, asset, amount):
    key = generate_ci_key(user_id, asset)
    timestamp = int(time.time())
    redis_client.hset(key, mapping={
        "timestamp": timestamp,
        "amount": amount
    })
    print(f"Set Credit Inventory for {user_id}, {asset}: {amount}")

# Get Credit Inventory
def get_credit_inventory(user_id, asset):
    key = generate_ci_key(user_id, asset)
    result = redis_client.hgetall(key)
    if not result:
        return None
    
    # Convert bytes to strings
    return {k.decode('utf-8'): v.decode('utf-8') for k, v in result.items()}

# Update Credit Inventory
def update_credit_inventory(user_id, asset, amount_delta):
    key = generate_ci_key(user_id, asset)
    timestamp = int(time.time())
    
    # Update timestamp
    redis_client.hset(key, "timestamp", timestamp)
    
    # Update amount
    redis_client.hincrbyfloat(key, "amount", amount_delta)
    
    # Get updated amount
    updated_amount = redis_client.hget(key, "amount").decode('utf-8')
    print(f"Updated Credit Inventory for {user_id}, {asset}: {updated_amount}")

# Example usage
user_id = "user123"
asset = "BTC"

# Set initial Credit Inventory
set_credit_inventory(user_id, asset, 10.0)

# Get Credit Inventory
ci = get_credit_inventory(user_id, asset)
print(f"Credit Inventory: {ci}")

# Update Credit Inventory (decrease by 2.5)
update_credit_inventory(user_id, asset, -2.5)

# Get updated Credit Inventory
ci = get_credit_inventory(user_id, asset)
print(f"Updated Credit Inventory: {ci}")
```

## Settlement API

The Settlement API is used for settlement processes in the Redis Mirror system.

### Key Structure

Settlement keys follow standardized naming conventions:

```
settlement:{user_id}
exchange:{custodian_id}:settlement_report
exchange:{custodian_id}:settlement_completion
```

Where:
- `{user_id}` is the user identifier
- `{custodian_id}` is the custodian identifier

### Stream Structure

Settlement streams follow standardized naming conventions:

```
mirror:settlement:individual:response
mirror:settlement:batch:response
```

### Implementation Example

```python
# Python example of working with Settlement API
from sdk_ce.redis_mirror_core import RedisConnectionManager, Configuration, ConfigurationProfile
from sdk_ce.redis_mirror_core import StreamPublisher

# Load configuration
config = ConfigurationProfile.development()

# Create connection manager
connection_manager = RedisConnectionManager(
    wsp_config=config.get_wsp_redis_config(),
    replica_config=config.get_replica_config()
)

# Get Redis client
client = connection_manager.get_wsp_client()

# Create stream publisher for individual settlement responses
individual_stream = "mirror:settlement:individual:response"
individual_publisher = StreamPublisher(client, individual_stream)

# Create stream publisher for batch settlement responses
batch_stream = "mirror:settlement:batch:response"
batch_publisher = StreamPublisher(client, batch_stream)

# Publish individual settlement response
individual_response = {
    "settlement_id": "settlement-20250404-user123",
    "timestamp": str(int(time.time())),
    "reference_id": "original-settlement-request-id",
    "user_id": "user123",
    "status": "completed",
    "assets_settled": [
        {"asset": "BTC", "expected": "0.5", "actual": "0.5", "status": "settled"},
        {"asset": "ETH", "expected": "10.0", "actual": "10.0", "status": "settled"},
        {"asset": "USDT", "expected": "67500.00", "actual": "67500.00", "status": "settled"}
    ],
    "discrepancies": []
}

individual_publisher.publish_event("settlement_response", individual_response)

# Publish batch settlement response
batch_response = {
    "batch_id": "settlement-batch-20250404",
    "timestamp": str(int(time.time())),
    "settlement_date": "2025-04-04",
    "total_settlements": "15",
    "status": "completed",
    "summary": {
        "assets_settled": [
            {"asset": "BTC", "total_amount": "25.5"},
            {"asset": "ETH", "total_amount": "150.0"},
            {"asset": "USDT", "total_amount": "1250000.0"}
        ],
        "discrepancies": [
            {"settlement_id": "settlement-20250404-user456", "asset": "ETH", "expected": "10.0", "actual": "9.8", "reason": "fee deduction"}
        ]
    }
}

batch_publisher.publish_event("batch_settlement_response", batch_response)
```

## Stream Processing Patterns

Redis Mirror implements several patterns for effective stream processing:

### Consumer Group Pattern

```mermaid
flowchart LR
    P[Producer] -->|XADD| S[Stream]
    S -->|XREADGROUP| C1[Consumer 1]
    S -->|XREADGROUP| C2[Consumer 2]
    C1 -->|XACK| S
    C2 -->|XACK| S
```

This pattern ensures:
- Each message is processed by only one consumer in the group
- Messages are tracked until explicitly acknowledged
- Failed processing can be detected and recovered

### Implementation Example

```python
# Python example of using consumer groups
from sdk_ce.redis_mirror_core import RedisConnectionManager, Configuration, ConfigurationProfile
from sdk_ce.redis_mirror_core import StreamProcessor

# Load configuration
config = ConfigurationProfile.development()

# Create connection manager
connection_manager = RedisConnectionManager(
    wsp_config=config.get_wsp_redis_config(),
    replica_config=config.get_replica_config()
)

# Get Redis client
client = connection_manager.get_wsp_client()

# Define message processor
def message_processor(message):
    """
    Process a message from the stream.
    
    Args:
        message: Dictionary containing the message fields and values
        
    Returns:
        True if the message was processed successfully, False otherwise
    """
    try:
        print(f"Processing message: {message}")
        
        # Check if this is an event
        if "event_type" in message:
            event_type = message["event_type"]
            print(f"Received event of type: {event_type}")
            
            # Process different event types
            if event_type == "credit_response":
                print(f"Credit response for user {message.get('uid')}: {message.get('status')}")
            elif event_type == "settlement_response":
                print(f"Settlement response for user {message.get('user_id')}: {message.get('status')}")
        
        # Simulate processing time
        time.sleep(0.1)
        
        return True
    except Exception as e:
        print(f"Error processing message: {e}")
        return False

# Create stream processor
stream_name = "mirror:credit:response"
group_name = "wsp-consumer-group"
consumer_name = f"consumer-{uuid.uuid4()}"

processor = StreamProcessor(
    client,
    stream_name,
    group_name,
    consumer_name,
    auto_create_group=True,
    max_retry_count=3,
    retry_delay_ms=1000,
    block_ms=2000,
    batch_size=10
)

# Process messages
processor.process_messages(message_processor)
```

## Error Handling and Recovery

Redis Mirror implements robust error handling for stream processing:

```python
# Python example of error handling and recovery
from sdk_ce.redis_mirror_core import RedisConnectionManager, Configuration, ConfigurationProfile
from sdk_ce.redis_mirror_core import get_pending_messages, claim_pending_messages

# Load configuration
config = ConfigurationProfile.development()

# Create connection manager
connection_manager = RedisConnectionManager(
    wsp_config=config.get_wsp_redis_config(),
    replica_config=config.get_replica_config()
)

# Get Redis client
client = connection_manager.get_wsp_client()

# Check for pending messages
stream_name = "mirror:credit:response"
group_name = "wsp-consumer-group"
consumer_name = f"consumer-{uuid.uuid4()}"

pending = get_pending_messages(
    client,
    stream_name,
    group_name,
    count=10
)

if pending:
    print(f"Found {len(pending)} pending messages")
    
    # Get message IDs to claim
    message_ids = [item['message_id'] for item in pending]
    
    # Claim the messages
    claimed = claim_pending_messages(
        client,
        stream_name,
        group_name,
        consumer_name,
        60000,  # 60 seconds
        message_ids
    )
    
    # Process each claimed message
    for message_id, message_data in claimed:
        # Convert bytes to strings
        message_dict = {k.decode('utf-8'): v.decode('utf-8') 
                        for k, v in message_data.items()}
        
        print(f"Processing claimed message: {message_dict}")
```

## Best Practices

### 1. Use Transactions for Related Updates

When updating related CI keys, use Redis transactions to ensure atomicity:

```python
# Start a transaction
pipe = redis_client.pipeline()

# Update BTC credit (decrease)
pipe.hincrbyfloat(f"CI:user123:BTC", "amount", -6.0)
pipe.hset(f"CI:user123:BTC", "timestamp", int(time.time()))

# Update USDT credit (increase)
pipe.hincrbyfloat(f"CI:user123:USDT", "amount", 420000.0)
pipe.hset(f"CI:user123:USDT", "timestamp", int(time.time()))

# Execute the transaction
pipe.execute()
```

### 2. Efficient Stream Processing

Use consumer groups for reliable stream processing:

```python
# Create a consumer group
create_consumer_group(client, stream_name, group_name)

# Read as a consumer group with batching
processor = StreamProcessor(
    client,
    stream_name,
    group_name,
    consumer_name,
    batch_size=10
)

# Process messages in batches for efficiency
processor.process_messages(message_processor)
```

### 3. Stream Trimming

Prevent streams from growing indefinitely:

```python
# Add a message and trim the stream to approximately 1000 messages
publisher = StreamPublisher(client, stream_name, max_len=1000)
publisher.publish(message)

# Explicitly trim a stream
publisher.trim()
```

### 4. Error Handling

Implement robust error handling for stream operations:

```python
try:
    # Create a consumer group
    create_consumer_group(client, stream_name, group_name)
except redis.exceptions.ResponseError as e:
    # Ignore error if group already exists
    if "BUSYGROUP" not in str(e):
        raise
```

### 5. Double-Entry Verification

Regularly verify that the sum of all CI entries balances to zero (accounting principle).

### 6. Monitoring and Metrics

Track key metrics for Redis Mirror operations:

- Stream processing latency
- Consumer group pending messages
- Credit inventory balance reconciliation
- Redis memory usage
- Command throughput

---

**Next:**
- Data Structures - Detailed information about Redis data structures used
- Credit Management - Detailed information about credit management processes
- Redis Keys - Documentation of Redis key standards