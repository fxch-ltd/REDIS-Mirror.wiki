# Redis Mirror Data Structures

This document provides a comprehensive reference for the data structures used in Redis Mirror. Understanding these data structures is essential for implementing and extending the Redis Mirror standard.

## Overview

Redis Mirror uses a variety of data structures to represent and manage the state of the system. These data structures are stored in Redis and are accessed by the various components of the system.

```mermaid
flowchart TD
    DATA[Redis Mirror Data] -->|"Stored As"| REDIS_DS[Redis Data Structures]
    REDIS_DS -->|"Types"| STRING[Strings]
    REDIS_DS -->|"Types"| HASH[Hashes]
    REDIS_DS -->|"Types"| LIST[Lists]
    REDIS_DS -->|"Types"| SET[Sets]
    REDIS_DS -->|"Types"| ZSET[Sorted Sets]
    REDIS_DS -->|"Types"| STREAM[Streams]
    
    DATA -->|"Represents"| LOGICAL_DS[Logical Data Structures]
    LOGICAL_DS -->|"Types"| PLEDGE[Pledge]
    LOGICAL_DS -->|"Types"| CREDIT[Credit Inventory]
    LOGICAL_DS -->|"Types"| SETTLEMENT[Settlement]
    LOGICAL_DS -->|"Types"| USER[User]
    LOGICAL_DS -->|"Types"| ASSET[Asset]
```

*Figure 1: Redis Mirror data structure overview*

## Redis Data Structures

Redis Mirror leverages the following Redis data structures:

### Strings

Strings are used to store simple values, such as configuration settings, status flags, and counters.

**Example:**

```
SET custodian:acme:status "active"
SET exchange:binance:status "active"
SET settlement:20230404:status "completed"
```

### Hashes

Hashes are used to store structured data with multiple fields, such as user profiles, asset details, and pledge information.

**Example:**

```
HSET custodian:acme:user:123 id "123" name "John Doe" email "john@example.com"
HSET asset:BTC name "Bitcoin" decimals "8" symbol "BTC"
HSET pledge:456 user_id "123" asset_id "BTC" amount "1.5" status "confirmed"
```

### Lists

Lists are used to store ordered collections of items, such as event logs, message queues, and historical data.

**Example:**

```
LPUSH custodian:acme:events '{"type":"pledge","user_id":"123","asset_id":"BTC","amount":"1.5","timestamp":1680566400}'
LPUSH exchange:binance:events '{"type":"credit","user_id":"123","asset_id":"BTC","amount":"1.5","timestamp":1680566410}'
```

### Sets

Sets are used to store unordered collections of unique items, such as user permissions, supported assets, and active sessions.

**Example:**

```
SADD custodian:acme:supported_assets "BTC" "ETH" "USDT"
SADD exchange:binance:supported_assets "BTC" "ETH" "USDT" "BNB"
SADD user:123:permissions "pledge" "unpledge" "withdraw"
```

### Sorted Sets

Sorted sets are used to store ordered collections of items with scores, such as prioritized tasks, rate-limited operations, and time-based data.

**Example:**

```
ZADD settlement:queue 1680566400 '{"custodian_id":"acme","exchange_id":"binance","timestamp":1680566400}'
ZADD rate_limit:custodian:acme 1680566400 '{"operation":"pledge","count":1}'
ZADD user:123:recent_pledges 1680566400 '{"asset_id":"BTC","amount":"1.5"}'
```

### Streams

Streams are used to store append-only collections of items with automatic ID generation, such as event streams, message buses, and activity logs.

**Example:**

```
XADD custodian:acme:stream * type pledge user_id 123 asset_id BTC amount 1.5
XADD exchange:binance:stream * type credit user_id 123 asset_id BTC amount 1.5
XADD settlement * type initiated custodian_id acme exchange_id binance
```

## Logical Data Structures

Redis Mirror defines several logical data structures that are mapped to the underlying Redis data structures:

### Pledge

A pledge represents a user's commitment to lock assets at their WSP for use on an exchange.

```mermaid
classDiagram
    class Pledge {
        +String id
        +String userId
        +String custodianId
        +String assetId
        +Decimal amount
        +String status
        +Timestamp createdAt
        +Timestamp updatedAt
    }
```

*Figure 2: Pledge data structure*

#### Redis Representation

Pledges are stored as Redis hashes:

```
HSET pledge:{id} id "{id}" user_id "{userId}" custodian_id "{custodianId}" asset_id "{assetId}" amount "{amount}" status "{status}" created_at "{createdAt}" updated_at "{updatedAt}"
```

Active pledges are also tracked in a sorted set for efficient querying:

```
ZADD custodian:{custodianId}:user:{userId}:pledges {createdAt} "{id}"
```

### Credit Inventory

Credit inventory represents the credit extended to a user or custodian by an exchange.

```mermaid
classDiagram
    class CreditInventory {
        +String id
        +String userId
        +String custodianId
        +String exchangeId
        +String assetId
        +Decimal amount
        +Timestamp createdAt
        +Timestamp updatedAt
    }
```

*Figure 3: Credit Inventory data structure*

#### Redis Representation

Credit inventory is stored as Redis hashes:

```
HSET credit:{id} id "{id}" user_id "{userId}" custodian_id "{custodianId}" exchange_id "{exchangeId}" asset_id "{assetId}" amount "{amount}" created_at "{createdAt}" updated_at "{updatedAt}"
```

Active credit inventory is also tracked in a sorted set for efficient querying:

```
ZADD exchange:{exchangeId}:user:{userId}:credit {createdAt} "{id}"
```

### Settlement

Settlement represents the reconciliation of trading activity at the end of the day.

```mermaid
classDiagram
    class Settlement {
        +String id
        +String custodianId
        +String exchangeId
        +Date settlementDate
        +String status
        +Map~String, Map~String, Decimal~~ positions
        +Timestamp createdAt
        +Timestamp updatedAt
    }
```

*Figure 4: Settlement data structure*

#### Redis Representation

Settlements are stored as Redis hashes for the metadata:

```
HSET settlement:{id} id "{id}" custodian_id "{custodianId}" exchange_id "{exchangeId}" settlement_date "{settlementDate}" status "{status}" created_at "{createdAt}" updated_at "{updatedAt}"
```

And as Redis hashes for the positions:

```
HSET settlement:{id}:positions:{userId}:{assetId} amount "{amount}"
```

Active settlements are also tracked in a sorted set for efficient querying:

```
ZADD custodian:{custodianId}:exchange:{exchangeId}:settlements {settlementDate} "{id}"
```

### User

User represents a user of the system, either at a WSP or an exchange.

```mermaid
classDiagram
    class User {
        +String id
        +String custodianId
        +String name
        +String email
        +Set~String~ permissions
        +Map~String, String~ metadata
        +Timestamp createdAt
        +Timestamp updatedAt
    }
```

*Figure 5: User data structure*

#### Redis Representation

Users are stored as Redis hashes:

```
HSET custodian:{custodianId}:user:{id} id "{id}" name "{name}" email "{email}" created_at "{createdAt}" updated_at "{updatedAt}"
```

User permissions are stored as Redis sets:

```
SADD custodian:{custodianId}:user:{id}:permissions "pledge" "unpledge" "withdraw"
```

User metadata is stored as Redis hashes:

```
HSET custodian:{custodianId}:user:{id}:metadata key1 "value1" key2 "value2"
```

### Asset

Asset represents a digital asset that can be pledged and traded.

```mermaid
classDiagram
    class Asset {
        +String id
        +String name
        +String symbol
        +Integer decimals
        +Map~String, String~ metadata
        +Timestamp createdAt
        +Timestamp updatedAt
    }
```

*Figure 6: Asset data structure*

#### Redis Representation

Assets are stored as Redis hashes:

```
HSET asset:{id} id "{id}" name "{name}" symbol "{symbol}" decimals "{decimals}" created_at "{createdAt}" updated_at "{updatedAt}"
```

Asset metadata is stored as Redis hashes:

```
HSET asset:{id}:metadata key1 "value1" key2 "value2"
```

## Event Structures

Redis Mirror uses events to communicate between components. These events are stored in Redis streams.

### Pledge Event

```json
{
  "type": "pledge",
  "custodianId": "acme",
  "userId": "123",
  "assetId": "BTC",
  "amount": "1.5",
  "status": "pending",
  "timestamp": 1680566400
}
```

### Credit Event

```json
{
  "type": "credit",
  "exchangeId": "binance",
  "custodianId": "acme",
  "userId": "123",
  "assetId": "BTC",
  "amount": "1.5",
  "status": "confirmed",
  "timestamp": 1680566410
}
```

### Settlement Event

```json
{
  "type": "settlement",
  "custodianId": "acme",
  "exchangeId": "binance",
  "settlementDate": "2023-04-04",
  "status": "initiated",
  "timestamp": 1680566420
}
```

## Data Relationships

The relationships between the various data structures are illustrated in the following diagram:

```mermaid
erDiagram
    USER ||--o{ PLEDGE : "creates"
    USER ||--o{ CREDIT_INVENTORY : "receives"
    PLEDGE ||--o{ CREDIT_INVENTORY : "generates"
    CUSTODIAN ||--o{ USER : "manages"
    CUSTODIAN ||--o{ PLEDGE : "processes"
    EXCHANGE ||--o{ CREDIT_INVENTORY : "issues"
    EXCHANGE ||--o{ SETTLEMENT : "initiates"
    CUSTODIAN ||--o{ SETTLEMENT : "participates"
    ASSET ||--o{ PLEDGE : "pledged"
    ASSET ||--o{ CREDIT_INVENTORY : "credited"
    SETTLEMENT ||--o{ POSITION : "contains"
    USER ||--o{ POSITION : "holds"
    ASSET ||--o{ POSITION : "denominated"
```

*Figure 7: Data relationships*

## Redis Key Patterns

Redis Mirror uses a standardized key naming convention to ensure consistency and avoid key collisions.

### Key Namespace

The general pattern for Redis keys is:

```
{entity}:{id}[:{subentity}[:{subid}]][:{attribute}]
```

Where:
- `{entity}` is the type of entity (e.g., custodian, exchange, user, pledge)
- `{id}` is the unique identifier for the entity
- `{subentity}` is an optional sub-entity type
- `{subid}` is an optional unique identifier for the sub-entity
- `{attribute}` is an optional attribute name

### Common Key Patterns

| Pattern | Description | Example |
|---------|-------------|---------|
| `custodian:{id}` | Custodian metadata | `custodian:acme` |
| `custodian:{id}:user:{userId}` | User at custodian | `custodian:acme:user:123` |
| `custodian:{id}:user:{userId}:pledges` | User's pledges at custodian | `custodian:acme:user:123:pledges` |
| `exchange:{id}` | Exchange metadata | `exchange:binance` |
| `exchange:{id}:user:{userId}` | User at exchange | `exchange:binance:user:123` |
| `exchange:{id}:user:{userId}:credit` | User's credit at exchange | `exchange:binance:user:123:credit` |
| `pledge:{id}` | Pledge metadata | `pledge:456` |
| `credit:{id}` | Credit inventory metadata | `credit:789` |
| `settlement:{id}` | Settlement metadata | `settlement:abc` |
| `settlement:{id}:positions:{userId}:{assetId}` | Settlement position | `settlement:abc:positions:123:BTC` |
| `asset:{id}` | Asset metadata | `asset:BTC` |
| `custodian:{id}:stream` | Custodian event stream | `custodian:acme:stream` |
| `exchange:{id}:stream` | Exchange event stream | `exchange:binance:stream` |
| `settlement` | Settlement event stream | `settlement` |

## Data Serialization

Redis Mirror uses JSON for data serialization when storing complex data structures in Redis.

### JSON Schema

The following JSON schemas define the structure of the serialized data:

#### Pledge Schema

```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string" },
    "userId": { "type": "string" },
    "custodianId": { "type": "string" },
    "assetId": { "type": "string" },
    "amount": { "type": "string" },
    "status": { "type": "string", "enum": ["pending", "confirmed", "rejected", "settled"] },
    "createdAt": { "type": "integer" },
    "updatedAt": { "type": "integer" }
  },
  "required": ["id", "userId", "custodianId", "assetId", "amount", "status", "createdAt"]
}
```

#### Credit Inventory Schema

```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string" },
    "userId": { "type": "string" },
    "custodianId": { "type": "string" },
    "exchangeId": { "type": "string" },
    "assetId": { "type": "string" },
    "amount": { "type": "string" },
    "createdAt": { "type": "integer" },
    "updatedAt": { "type": "integer" }
  },
  "required": ["id", "userId", "custodianId", "exchangeId", "assetId", "amount", "createdAt"]
}
```

#### Settlement Schema

```json
{
  "type": "object",
  "properties": {
    "id": { "type": "string" },
    "custodianId": { "type": "string" },
    "exchangeId": { "type": "string" },
    "settlementDate": { "type": "string", "format": "date" },
    "status": { "type": "string", "enum": ["initiated", "in_progress", "completed", "failed"] },
    "positions": {
      "type": "object",
      "additionalProperties": {
        "type": "object",
        "additionalProperties": { "type": "string" }
      }
    },
    "createdAt": { "type": "integer" },
    "updatedAt": { "type": "integer" }
  },
  "required": ["id", "custodianId", "exchangeId", "settlementDate", "status", "createdAt"]
}
```

## Data Validation

Redis Mirror implementations should validate data before storing it in Redis to ensure data integrity.

### Validation Rules

The following validation rules should be applied:

1. **Required Fields**: All required fields must be present
2. **Data Types**: Fields must have the correct data type
3. **Enumerations**: Fields with enumerated values must have valid values
4. **Decimal Values**: Decimal values must be valid and have the correct precision
5. **Timestamps**: Timestamps must be valid Unix timestamps
6. **IDs**: IDs must be valid and unique
7. **References**: References to other entities must be valid

### Validation Example

```python
# Pledge validation example
class ValidationException(Exception):
    pass

def validate_pledge(pledge):
    """
    Validate a pledge object before storing it in Redis.
    
    Args:
        pledge: Dictionary containing pledge data
        
    Raises:
        ValidationException: If the pledge data is invalid
    """
    # Check required fields
    if not pledge.get('id'):
        raise ValidationException("Pledge ID is required")
    
    if not pledge.get('user_id'):
        raise ValidationException("User ID is required")
    
    if not pledge.get('custodian_id'):
        raise ValidationException("Custodian ID is required")
    
    if not pledge.get('asset_id'):
        raise ValidationException("Asset ID is required")
    
    if pledge.get('amount') is None:
        raise ValidationException("Amount is required")
    
    if not pledge.get('status'):
        raise ValidationException("Status is required")
    
    # Check enumerations
    valid_statuses = ["pending", "confirmed", "rejected", "settled"]
    if pledge['status'] not in valid_statuses:
        raise ValidationException(f"Invalid status: {pledge['status']}")
    
    # Check decimal values
    try:
        from decimal import Decimal
        Decimal(pledge['amount'])
    except (ValueError, TypeError):
        raise ValidationException(f"Invalid amount: {pledge['amount']}")
    
    # Check timestamps
    if not pledge.get('created_at') or int(pledge['created_at']) <= 0:
        raise ValidationException("Invalid created timestamp")
    
    if pledge.get('updated_at') and int(pledge['updated_at']) <= 0:
        raise ValidationException("Invalid updated timestamp")
```

## Data Migration

As the Redis Mirror standard evolves, data structures may need to be migrated to new formats.

### Migration Strategies

The following migration strategies can be used:

1. **In-Place Migration**: Update data in place as it is accessed
2. **Batch Migration**: Migrate data in batches during maintenance windows
3. **Dual-Write**: Write to both old and new formats during a transition period
4. **Read-Old-Write-New**: Read from old format, write to new format during a transition period

### Migration Example

```python
# In-place migration example
def get_pledge(redis_client, pledge_id):
    """
    Get a pledge from Redis, migrating it to the new format if necessary.
    
    Args:
        redis_client: Redis client
        pledge_id: ID of the pledge to get
        
    Returns:
        Dictionary containing pledge data
    """
    # Get pledge from Redis
    pledge_key = f"pledge:{pledge_id}"
    pledge_data = redis_client.hgetall(pledge_key)
    
    # Convert bytes to strings if needed
    if isinstance(next(iter(pledge_data.keys()), b''), bytes):
        pledge_data = {k.decode('utf-8'): v.decode('utf-8') for k, v in pledge_data.items()}
    
    # Check if pledge needs migration
    if 'wsp_id' in pledge_data and 'custodian_id' not in pledge_data:
        # Migrate from old format (wsp_id) to new format (custodian_id)
        pledge_data['custodian_id'] = pledge_data['wsp_id']
        
        # Update pledge in Redis
        redis_client.hmset(pledge_key, {'custodian_id': pledge_data['custodian_id']})
    
    # Convert to pledge object
    pledge = {
        'id': pledge_id,
        'user_id': pledge_data.get('user_id'),
        'custodian_id': pledge_data.get('custodian_id'),
        'asset_id': pledge_data.get('asset_id'),
        'amount': pledge_data.get('amount'),
        'status': pledge_data.get('status'),
        'created_at': int(pledge_data.get('created_at', 0))
    }
    
    if 'updated_at' in pledge_data:
        pledge['updated_at'] = int(pledge_data['updated_at'])
    
    return pledge
```

## Summary

Redis Mirror uses a variety of Redis data structures to represent and manage the state of the system. The key data structures include:

1. **Pledge**: Represents a user's commitment to lock assets at their WSP
2. **Credit Inventory**: Represents the credit extended to a user or custodian by an exchange
3. **Settlement**: Represents the reconciliation of trading activity at the end of the day
4. **User**: Represents a user of the system
5. **Asset**: Represents a digital asset that can be pledged and traded

These data structures are stored in Redis using a standardized key naming convention and are serialized using JSON. Data validation ensures data integrity, and migration strategies enable evolution of the data structures over time.

---

**Next:**
- API Reference - API reference for Redis Mirror
- Redis Keys - Documentation of Redis key standards