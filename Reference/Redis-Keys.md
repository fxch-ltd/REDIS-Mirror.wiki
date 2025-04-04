# Redis Mirror Key Standards

This document provides a comprehensive reference for the Redis key patterns and stream operations used in the Redis Mirror Community Edition system, based on the actual implementation.

## Key Naming Patterns

Redis Mirror uses a consistent naming pattern for keys to facilitate organization, readability, and prevent key collisions.

```mermaid
flowchart TD
    subgraph "Key Pattern Structure"
        CI["CI:{user_id}:{asset}"]
        STREAM["Stream Keys"]
    end
```

## Credit Inventory Keys

The foundation of Redis Mirror is the Credit Inventory (CI) system, which represents the double-entry bookkeeping mechanism for tracking pledged assets and obligations:

| Key Pattern | Type | Description | Example |
|-------------|------|-------------|---------|
| `CI:{user_id}:{asset}` | Hash | Credit Inventory - represents the "loan" that the Exchange provides to Users | `CI:42220:BTC` |

### Key Characteristics

- `CI:{user_id}:{asset}` 
  - Represents the double-entry bookkeeping entry for a user's credit
  - Used for tracking what assets a user owes or has been credited
  - Contains fields such as `timestamp` and `amount`

### Example Operations

```
# Setting credit inventory values
HSET CI:42220:BTC timestamp "2023-04-04T12:00:00" amount 10.5

# Updating credit inventory (decreasing available credit)
HINCRBYFLOAT CI:42220:BTC amount -0.5
```

## Redis Streams

Redis Mirror leverages Redis Streams for real-time event processing and communication between systems. Streams are append-only data structures that allow multiple producers to add messages and multiple consumers to read messages.

### Stream Key Patterns

Redis Mirror uses various stream keys for different types of events and communication channels:

| Stream Name | Purpose | Example Message Structure |
|-------------|---------|---------------------------|
| `mirror:credit:request` | Used by WSPs/FXCH to request credit changes | See Credit Request Stream Format below |
| `mirror:credit:response` | Used by Exchanges to respond to credit requests | See Credit Response Stream Format below |
| `mirror:settlement:batch:response` | Used for batch settlement acknowledgments | See Settlement Batch Response Format below |
| `mirror:settlement:individual:response` | Used for individual settlement responses | See Settlement Individual Response Format below |


### Credit Request and Response Streams

Redis Mirror uses dedicated streams for Credit Inventory (CI) management:

| Stream Key | Purpose | Direction |
|------------|---------|-----------|
| `mirror:credit:request` | Used by WSPs/FXCH to request credit changes | WSP/FXCH → Exchange |
| `mirror:credit:response` | Used by Exchanges to respond to credit requests | Exchange → WSP/FXCH |

#### Credit Request Stream Format

Messages in the `mirror:credit:request` stream follow this format:

```json
{
  "custodian": "ledger",
  "request_id": "12h456k89",
  "uid": "295478",
  "timestamp": 1723629590,
  "asset": "usdt",
  "c_change": "+20000",
  "ci": "120000",
  "chain": "Ethereum",
  "address": "12btB5jnZii5seBtuAVYCmD2f3n4nKGZEv"
}
```

| Field | Description |
|-------|-------------|
| `custodian` | Identifier of the WSP or FXCH node |
| `request_id` | Unique identifier for the request |
| `uid` | User ID on the Exchange |
| `timestamp` | Unix timestamp of the request |
| `asset` | Asset type being adjusted (e.g., BTC, ETH, USDT) |
| `c_change` | Amount to change the Credit Inventory by (positive for increase, negative for decrease) |
| `ci` | The resulting Credit Inventory value if the request is accepted |
| `chain` | Blockchain network (for Level 0 pledges) |
| `address` | Wallet address (for Level 0 pledges) |

#### Credit Response Stream Format

Messages in the `mirror:credit:response` stream follow this format:

```json
{
  "custodian": "ledger",
  "request_id": "12h456k89",
  "uid": "295478",
  "timestamp": 1723643156,
  "asset": "usdt",
  "c_change": "+20000",
  "ci": "120000",
  "status": "accepted",
  "reject_reason": "n.a."
}
```

| Field | Description |
|-------|-------------|
| `custodian` | Identifier of the WSP or FXCH node |
| `request_id` | Unique identifier for the original request |
| `uid` | User ID on the Exchange |
| `timestamp` | Unix timestamp of the response |
| `asset` | Asset type being adjusted |
| `c_change` | Amount to change the Credit Inventory by (from the original request) |
| `ci` | The resulting Credit Inventory value |
| `status` | Either "accepted" or "rejected" |
| `reject_reason` | Explanation if rejected, "n.a." if accepted |

#### Settlement Batch Response Format

Messages in the `mirror:settlement:batch:response` stream follow this format:

```json
{
  "batch_id": "settlement-batch-20250404",
  "timestamp": 1712253600,
  "settlement_date": "2025-04-04",
  "total_settlements": 15,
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

| Field | Description |
|-------|-------------|
| `batch_id` | Unique identifier for the settlement batch |
| `timestamp` | Unix timestamp of the batch response |
| `settlement_date` | Date of the settlements in the batch |
| `total_settlements` | Number of settlements included in the batch |
| `status` | Overall status of the batch ("completed", "partial", "rejected", "pending") |
| `summary.assets_settled` | Summary of all assets settled in the batch |
| `summary.discrepancies` | List of any discrepancies found during settlement |

#### Settlement Individual Response Format

Messages in the `mirror:settlement:individual:response` stream follow this format:

```json
{
  "settlement_id": "settlement-20250404-user123",
  "timestamp": 1712243800,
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

| Field | Description |
|-------|-------------|
| `settlement_id` | Unique identifier for the settlement |
| `timestamp` | Unix timestamp of the response |
| `reference_id` | ID of the original settlement request |
| `user_id` | User ID associated with the settlement |
| `status` | Status of the settlement ("completed", "partial", "rejected", "pending") |
| `assets_settled` | Details of each asset settled, including expected and actual amounts |
| `discrepancies` | List of any discrepancies found during settlement |

### Writing to Streams

Adding messages to a Redis Stream is done using the `XADD` command. Each message consists of field-value pairs that represent the event data.

```
# Basic message addition
XADD some_stream * timestamp "2023-04-04T12:00:00" event_type "trade" user_id "42220" asset "BTC" amount "6.0"

# Adding a message with a specific ID
XADD some_stream 1712224800-0 timestamp "2023-04-04T12:00:00" event_type "pledge" user_id "42220" asset "BTC" amount "10.5"

# Adding a message with a maximum stream length
XADD some_stream MAXLEN ~ 1000 * timestamp "2023-04-04T12:00:00" event_type "settlement" user_id "42220" asset "BTC" amount "4.5"
```

Key parameters:
- Stream name: The identifier for the stream
- Message ID: `*` for auto-generation or a specific ID in the format `timestamp-sequence`
- Field-value pairs: The actual data of the message

### Reading from Streams

Redis provides multiple ways to read from streams, depending on your use case:

#### Simple Reading

```
# Read all messages from a stream
XRANGE some_stream - +

# Read messages within a specific ID range
XRANGE some_stream 1712224800-0 1712225000-0

# Read the last 10 messages
XREVRANGE some_stream + - COUNT 10
```

#### Blocking Reads

```
# Block until new messages arrive (or timeout after 5000ms)
XREAD BLOCK 5000 STREAMS some_stream $

# Read from multiple streams
XREAD BLOCK 5000 STREAMS stream1 stream2 $ $
```

### Consumer Groups

For reliable message processing, Redis Mirror uses consumer groups, which allow multiple consumers to coordinate message consumption:

```
# Create a consumer group
XGROUP CREATE some_stream mygroup 0 MKSTREAM

# Read messages as a consumer in a group (only new messages)
XREADGROUP GROUP mygroup consumer1 STREAMS some_stream >

# Read messages as a consumer in a group with a count limit
XREADGROUP GROUP mygroup consumer1 COUNT 10 STREAMS some_stream >

# Read pending messages (previously delivered but not acknowledged)
XREADGROUP GROUP mygroup consumer1 STREAMS some_stream 0
```

### Acknowledging Messages

After processing a message, consumers should acknowledge it to mark it as processed:

```
# Acknowledge a single message
XACK some_stream mygroup 1712224800-0

# Acknowledge multiple messages
XACK some_stream mygroup 1712224800-0 1712224800-1 1712224800-2
```

### Handling Pending Messages

Messages that have been delivered to consumers but not acknowledged remain in a "pending" state. Redis Mirror includes mechanisms to handle these pending messages:

```
# Get information about pending messages
XPENDING some_stream mygroup

# Get detailed information about specific pending messages
XPENDING some_stream mygroup - + 10

# Claim messages that another consumer failed to process
XCLAIM some_stream mygroup consumer2 60000 1712224800-0 1712224800-1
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
# Create a consumer group if it doesn't exist
try:
    client.xgroup_create(stream_name, group_name, id='0', mkstream=True)
except redis.exceptions.ResponseError as e:
    if "BUSYGROUP" not in str(e):
        raise

# Read messages as a consumer
messages = client.xreadgroup(group_name, consumer_name, {stream_name: '>'}, count=10, block=5000)

# Process messages
for stream_name, message_list in messages:
    for message_id, message_data in message_list:
        # Process the message
        process_message(message_data)
        
        # Acknowledge the message
        client.xack(stream_name, group_name, message_id)
```

### Error Handling and Recovery

Redis Mirror implements robust error handling for stream processing:

```python
# Check for pending messages
pending_info = client.xpending(stream_name, group_name)
if pending_info and pending_info['pending'] > 0:
    # Get details about pending messages
    pending_messages = client.xpending_range(
        stream_name, 
        group_name, 
        min=pending_info['min'], 
        max=pending_info['max'], 
        count=pending_info['pending']
    )
    
    # Process pending messages
    for pending_message in pending_messages:
        message_id = pending_message['message_id']
        # Claim the message
        client.xclaim(
            stream_name, 
            group_name, 
            consumer_name, 
            min_idle_time=60000,  # 60 seconds
            message_ids=[message_id]
        )
        
        # Get the message data
        message_data = client.xrange(stream_name, min=message_id, max=message_id)[0][1]
        
        # Process the message
        process_message(message_data)
        
        # Acknowledge the message
        client.xack(stream_name, group_name, message_id)
```

## Credit Inventory (CI) Model

The Redis Mirror Community Edition implements a 1:1 Off-Exchange model (Level 0) using a Credit Inventory (CI) system. This represents the double-entry bookkeeping mechanism for tracking pledged assets and obligations.

### Example CI Workflow

When a user pledges assets to an Exchange via a WSP:

```
# User pledges 10 BTC
HSET CI:42220:BTC timestamp "2023-04-04T12:00:00" amount 10.0
# Credit Inventory shows user has 10 BTC credit
```

When a user trades 6 BTC for USDT:

```
# Decrease BTC credit
HINCRBYFLOAT CI:42220:BTC amount -6.0
# Increase USDT credit
HINCRBYFLOAT CI:42220:USDT amount 420000.0
```

## Implementation Details

### Replication Flow

In the Community Edition, the Redis Mirror facilitates communication between the WSP's system and the Exchange:

```mermaid
flowchart LR
    WSP[WSP/Custodian] -->|"Pledge/Unpledge"| REDIS[Redis Mirror]
    REDIS -->|"Credit/Update Inventory"| EXCHANGE[Exchange]
    EXCHANGE -->|"Settlement Reports"| WSP
```

### Key Update Flow

Credit Inventory (CI) keys are the central mechanism for tracking pledged assets and user credit:

```mermaid
sequenceDiagram
    participant User
    participant WSP
    participant Redis as Redis Mirror
    participant Exchange
    
    User->>WSP: Pledge 10 BTC
    WSP->>Redis: Update CI:42220:BTC
    Redis->>Exchange: Notification
    Exchange->>Redis: Acknowledge credit
    
    User->>Exchange: Trade (SELL 6 BTC)
    Exchange->>Redis: Update credit inventory
    Note over Redis,Exchange: CI:42220:BTC -6.0<br>CI:42220:USDT +420000.0
```

## Redis Mirror for Off-Exchange Non-Custodial Pledge Model

The Community Edition focuses on the 1:1 Off-Exchange model where a user can pledge assets through a WSP to an Exchange without transferring them. The process works as follows:

1. User pledges assets to their Exchange account using WSP's UI
2. Exchange credits the pledged amounts (creates/updates CI keys)
3. User trades with the credited assets
4. At agreed End-of-Day time, Exchange produces a settlement report
5. WSP transfers all bought assets to Funding, then withdraws them
6. WSP deposits all sold assets plus negative P&L to Exchange
7. Exchange marks all day's entries as "settled" when complete

## Example Workflow: User Pledges and Trades

```
# User pledges 10 BTC with WSP UI
HSET CI:42220:BTC amount -10  # User "owes" 10 BTC (double-entry booking)

# User Sells 6 BTC/USDt @ 70,000
HINCRBYFLOAT CI:42220:BTC amount +6  # User owes 4 BTC now
HSET CI:42220:USDT amount +420000  # User is credited 420,000 USDT

# Settlement: WSP deposits SOLD assets from Pledge Vault
HINCRBYFLOAT CI:42220:BTC amount +4  # Now CI balance is 0, settlement complete
```

## Redis Namespace Convention

The standard namespace convention for Redis Mirror keys is:

```
custodian:uid:assetid:chainid:b_address:c_requestid:c_request:ci
```

Important points:
- Keys are always lowercase (Redis standard)
- A unique key exists per asset and account
- No mapping is required as the Exchange's exact asset and account IDs are used

## Best Practices

### 1. Use Transactions for Related Updates

When updating related CI keys, use Redis transactions to ensure atomicity:

```
# Start a transaction
MULTI
# Update BTC credit (decrease)
HINCRBYFLOAT CI:42220:BTC amount -6.0
# Update USDT credit (increase)
HINCRBYFLOAT CI:42220:USDT amount 420000.0
# Execute the transaction
EXEC
```

### 2. Efficient Stream Processing

Use consumer groups for reliable stream processing:

```
# Create a consumer group
XGROUP CREATE stream_name mygroup 0 MKSTREAM

# Read as a consumer group with batching
XREADGROUP GROUP mygroup myconsumer COUNT 10 STREAMS stream_name >

# Process messages in batches for efficiency
```

### 3. Stream Trimming

Prevent streams from growing indefinitely:

```
# Add a message and trim the stream to approximately 1000 messages
XADD stream_name MAXLEN ~ 1000 * field1 value1 field2 value2

# Explicitly trim a stream
XTRIM stream_name MAXLEN ~ 1000
```

### 4. Error Handling

Implement robust error handling for stream operations:

```python
try:
    # Create a consumer group
    client.xgroup_create(stream_name, group_name, id='0', mkstream=True)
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
- [Data Structures](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Reference-Data-Structures) - Detailed information about Redis data structures used
- [API Reference](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Reference-API-Reference) - API documentation for Redis Mirror
- [Credit Management](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Workflow/Credit-Management) - Detailed information about credit management processes