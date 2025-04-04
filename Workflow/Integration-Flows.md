# Redis Mirror Integration Flows

This document provides detailed information about the integration flows in Redis Mirror, focusing on how different components interact with each other through Redis streams and keys.

## Overview

Redis Mirror facilitates communication between Wallet Service Providers (WSPs), Exchanges, and other components through Redis streams and keys. These integration flows enable real-time event processing, credit management, and settlement operations.

```mermaid
flowchart TD
    A[Integration Flows] --> B1[Credit Management]
    A --> B2[Settlement Process]
    A --> B3[Event Handling]
    
    B1 --> C1[Credit Request]
    B1 --> C2[Credit Response]
    
    B2 --> D1[Settlement Report]
    B2 --> D2[Settlement Confirmation]
    
    B3 --> E1[Trade Events]
    B3 --> E2[System Events]
```

## Credit Management Flow

The Credit Change Management flow is a critical integration point between WSPs/FXCH and Exchanges, enabling the dynamic adjustment of Credit Inventory based on user actions and market conditions.

```mermaid
sequenceDiagram
    participant WSP as WSP/FXCH
    participant Redis
    participant Exchange
    
    WSP->>Redis: Publish Credit Request (mirror:credit:request)
    Redis->>Exchange: Notify Credit Request
    Exchange->>Exchange: Validate Request (see criteria below)
    Exchange->>Redis: Publish Credit Response (mirror:credit:response)
    Redis->>WSP: Notify Credit Response
    
    alt Request Accepted
        Exchange->>Exchange: Update User Account and CI
        WSP->>WSP: Update local state
    else Request Rejected
        WSP->>WSP: Handle rejection
    end
```

### Credit Request Validation

Exchanges must validate credit requests based on the following criteria:

#### For Credit Increases (Positive `c_change`):

1. Verify the custodian is recognized and approved
2. Confirm the account UID relates to a regular User or approved L2 account
3. Verify the Exchange offers credit in the requested asset
4. Ensure the increase is within risk parameters agreed with the Exchange
5. For Level 0 (not applicable for L2), verify the wallet address contains at least the amount in the CI field

#### For Credit Decreases (Negative `c_change`):

1. Verify the custodian is recognized and approved
2. Confirm the account UID relates to a regular User or approved L2 account
3. Verify the Exchange offers credit in the requested asset
4. Ensure there is enough inventory in the target account to support the CI decrease

### Request and Response Flow

1. **Credit Request**: WSP/FXCH publishes a message to `mirror:credit:request` stream
2. **Acknowledgement**: Exchange acknowledges receipt of the message (not approval)
3. **Validation**: Exchange performs validation checks based on request type
4. **Credit Response**: Exchange publishes decision to `mirror:credit:response` stream
5. **Processing**: 
   - If accepted, Exchange updates user account and CI records
   - If rejected, reason is provided in the response

### Credit Request Stream Format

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

### Credit Response Stream Format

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
  "reject_reason": ""
}
```

## Settlement Process Flow

The settlement process involves communication between the Exchange and WSP to reconcile trading activity and transfer assets appropriately.

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    participant User
    
    Note over Exchange: End of Day Processing
    Exchange->>Exchange: Generate settlement report for each user
    
    loop For each user
        Exchange->>Redis: XADD settlement:stream:{user_id} * type settlement report_id {report_id} timestamp {timestamp} data {settlement_data}
    end
    
    WSP->>Redis: XREAD BLOCK 0 STREAMS settlement:stream:{user_id} $
    Redis->>WSP: Return settlement stream entries
    
    WSP->>WSP: Process settlement reports
    WSP->>User: Notify settlement initiated
    
    WSP->>Exchange: Transfer BOUGHT assets
    Exchange->>Exchange: Update funding balances
    
    WSP->>Exchange: Transfer SOLD assets after confirmation
    Exchange->>Exchange: Decrease Credit Inventory (CI:{user_id}:{asset})
    
    Exchange->>Redis: XADD settlement:stream:{user_id} * type confirmation settlement_id {settlement_id} status completed
    WSP->>Redis: Receive settlement completion confirmation
    WSP->>WSP: Notify settlement completed
```

### Settlement Stream Data Format

```json
{
  "type": "settlement",
  "report_id": "settlement-20250404-user123",
  "timestamp": 1712224800,
  "data": {
    "eod_time": "2025-04-04T17:00:00Z",
    "user_id": "user123",
    "assets": {
      "bought": [
        {"asset_id": "BTC", "amount": "0.5", "price": "65000.00"},
        {"asset_id": "ETH", "amount": "10.0", "price": "3500.00"}
      ],
      "sold": [
        {"asset_id": "USDT", "amount": "67500.00", "price": "1.00"}
      ]
    },
    "net_position": {
      "BTC": "+0.5",
      "ETH": "+10.0",
      "USDT": "-67500.00"
    },
    "settlement_instructions": {
      "deposit_address": "0x1234...",
      "withdrawal_address": "0xabcd..."
    }
  }
}
```

## Automatic CI Decrease During Settlement

During the settlement process, assets deposited into the Master Funding account automatically reduce the Credit Inventory:
## Settlement Reply Flow

The settlement reply mechanism enables the Exchange to provide acknowledgment and status information back to the WSP regarding settlement requests.

```mermaid
sequenceDiagram
    participant WSP
    participant Redis
    participant Exchange
    
    Note over WSP,Exchange: Settlement Request Flow
    WSP->>Redis: Publish settlement request
    Redis->>Exchange: Notify settlement request
    
    Exchange->>Exchange: Process settlement
    
    Note over WSP,Exchange: Individual Settlement Reply
    Exchange->>Redis: XADD mirror:settlement:individual:response * settlement_id {id} status {status} ...
    Redis->>WSP: Deliver individual settlement response
    
    Note over WSP,Exchange: Daily Batch Settlement Reply
    Exchange->>Exchange: Aggregate daily settlements
    Exchange->>Redis: XADD mirror:settlement:batch:response * batch_id {id} status {status} ...
    Redis->>WSP: Deliver batch settlement response
```

### Settlement Reply Integration Considerations

1. **Reliability**:
   - WSPs should persistently store settlement requests until acknowledged
   - Exchanges should implement idempotent settlement processing
   - Both parties should handle retry logic for failed settlements

2. **Reconciliation**:
   - WSPs should reconcile settlement responses against their records
   - Discrepancies should be flagged for manual review
   - Automated reconciliation processes should be implemented for efficiency

3. **Monitoring**:
   - Monitor settlement response times
   - Track settlement success rates
   - Alert on settlement failures or significant discrepancies

### Example Settlement Reply Flow

```mermaid
```mermaid
flowchart TD
    DEPOSIT[Asset Deposit to Master Funding] -->|"Trigger"| CHECK{CI exists for this asset?}
    CHECK -->|"Yes"| COMPARE{Deposit amount > CI?}
    CHECK -->|"No"| MAINTAIN[Maintain deposit in Master Funding]
    
    COMPARE -->|"No"| REDUCE[Reduce CI by deposit amount]
    COMPARE -->|"Yes"| REDUCEALL[Reduce CI to zero]
    REDUCEALL -->|"Remaining Amount"| MAINTAIN
    
    REDUCE -->|"Complete"| SETTLED[Mark CI as updated]
```

### Example Settlement Flow

1. Exchange accepted a Credit Request User made for 10 BTC:
   - Exchange Lends 10 BTC in user Master Funding account
   - Exchange records a BTC CI of 10
2. User SELLS 10 BTC/USDt @ 60,000
3. Settlement process:
   - Custodian withdraws 600,000 USDt
   - Custodian Deposits 10 BTC to Exchange Master Funding account
4. 10 BTC received into Master Funding get immediately offset from outstanding 10 BTC CI
5. Final balances: BTC = 0 & USDt = 0, all Exchange CI = 0

## Event Handling Flow

Redis Mirror uses Redis Pub/Sub and Streams for event handling, enabling real-time communication between components.

```mermaid
sequenceDiagram
    participant Producer
    participant Redis
    participant Consumer1
    participant Consumer2
    
    Producer->>Redis: XADD event_stream * event_type trade user_id 42220 asset BTC amount 1.5 price 65000
    
    par Consumer 1
        Consumer1->>Redis: XREAD BLOCK 0 STREAMS event_stream $
        Redis->>Consumer1: Return event data
        Consumer1->>Consumer1: Process event
    and Consumer 2
        Consumer2->>Redis: XREAD BLOCK 0 STREAMS event_stream $
        Redis->>Consumer2: Return event data
        Consumer2->>Consumer2: Process event
    end
```

### Event Stream Format

```json
{
  "event_type": "trade",
  "user_id": "42220",
  "asset": "BTC",
  "amount": "1.5",
  "price": "65000",
  "timestamp": "2025-04-04T12:00:00Z"
}
```

## Integration Considerations

### Error Handling

Implement robust error handling for all integration flows:

```mermaid
flowchart TD
    A[Error Handling] --> B1[Retry Logic]
    A --> B2[Dead Letter Queue]
    A --> B3[Monitoring]
    A --> B4[Alerting]
    
    B1 --> C1[Exponential Backoff]
    B1 --> C2[Max Retry Count]
    
    B2 --> D1[Unprocessable Messages]
    B2 --> D2[Manual Review]
    
    B3 --> E1[Stream Metrics]
    B3 --> E2[Processing Latency]
    
    B4 --> F1[Critical Errors]
    B4 --> F2[SLA Violations]
```

### Idempotency

Ensure all operations are idempotent to prevent duplicate processing:

1. Use unique request IDs for all operations
2. Check for existing processing markers before processing
3. Implement idempotent operations that can be safely retried

### Security

Implement security measures for all integration flows:

1. Validate all incoming messages against security policies
2. Use ACLs to restrict access to streams and keys
3. Encrypt sensitive data in transit and at rest
4. Implement authentication and authorization for all operations

### Performance

Optimize performance for high-throughput scenarios:

1. Use batching for high-volume operations
2. Implement stream trimming to prevent unbounded growth
3. Use consumer groups for parallel processing
4. Monitor and tune Redis performance

## Integration Testing

Test all integration flows thoroughly:

1. Unit tests for individual components
2. Integration tests for component interactions
3. End-to-end tests for complete flows
4. Performance tests for high-throughput scenarios
5. Chaos tests for resilience and recovery

---

**Next:**
- [Credit Management](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Credit-Management) - Detailed information about credit management processes
- [Settlement Process](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Settlement-Process) - Comprehensive guide to the settlement process
- [Redis Keys](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Reference/Redis-Keys) - Reference for Redis key patterns