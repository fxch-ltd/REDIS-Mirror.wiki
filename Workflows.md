# REDIS Mirror Workflows

This document provides detailed information about workflows in REDIS Mirror, focusing on how different components interact with each other through Redis streams and keys.

## Overview

REDIS Mirror facilitates communication between Wallet Service Providers (WSPs) and Exchanges through Redis streams and keys. These workflows enable real-time event processing, credit management, and settlement operations.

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

The Credit Change Management flow is a critical integration point between WSPs and Exchanges, enabling the dynamic adjustment of Credit Inventory based on User actions and Exchange responses.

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

Exchanges must validate credit requests based on the at least the following criteria:

#### For Credit Increases (Positive `c_change`):

1. Verify the custodian is recognized and approved
2. Confirm the account UID relates to an approved User master/funding account
3. Verify the Exchange offers credit in the requested asset
4. Ensure the increase is within risk parameters agreed by Exchange
5. Verify the wallet address contains at least the amount in the CI field

#### For Credit Decreases (Negative `c_change`):

1. Verify the custodian is recognized and approved
2. Confirm the account UID relates to an approved User master/funding account
3. Verify that there is a positive credit record in the requested asset
4. Ensure there is enough real inventory in the target master/funding account to support the CI decrease

### Request and Response Flow

1. **Credit Request**: WSP publishes a message to `mirror:credit:request` stream
2. **Acknowledgement**: Exchange acknowledges receipt of the message (not approval)
3. **Validation**: Exchange performs validation checks based on request type
4. **Credit Response**: Exchange publishes decision to `mirror:credit:response` stream
5. **Processing**:
   - If accepted, Exchanges updates user account, WSP modifies CI record
   - If rejected, reason is provided in the response pledge is inlocked

### Credit Request Stream Format

```json
{
  "custodian": "fireblocks",
  "request_id": "12h456k89",
  "uid": "295478",
  "timestamp": 1723629590,
  "asset": "usdt",
  "c_change": "+200000",
  "ci": "1200000",
  "chain": "Ethereum",
  "address": "12btB5jnZii5seBtuAVYCmD2f3n4nKGZEv"
}
```

### Credit Response Stream Format

```json
{
  "custodian": "fireblocks",
  "request_id": "12h456k89",
  "uid": "295478",
  "timestamp": 1723643156,
  "asset": "usdt",
  "c_change": "+200000",
  "ci": "1200000",
  "status": "accepted",
  "reject_reason": "n.a."
}
```

## Settlement Process Flow

The settlement process involves communication between the Exchange and WSP to settle the day's trading activity and move assets appropriately.

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    participant User
    
    Note over Exchange: End of Day Processing
    Exchange->>Exchange: Generate Settlement Obligations report for each user
    
    WSP->>Redis: XREAD BLOCK 0 STREAMS settlement:stream:{user_id} $
    Redis->>WSP: Return settlement stream entries
    
    WSP->>WSP: Process Settlement Obligations reports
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

During the settlement process, assets pulled by Exchange towards the User's master/funding account reduce the Credit Inventory (both in Exchange internal books and CI Key):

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
   - WSPs should monitor asset pull requests until blockchain confirmed
   - Exchanges should implement idempotent settlement processing
   - Both parties should handle retry logic for failed settlement pulls

2. **Reconciliation**:
   - WSPs should reconcile pull requests against CI changes
   - Discrepancies should be flagged for manual review
   - Automated reconciliation processes should be implemented for efficiency

3. **Monitoring**:
   - Monitor settlement response times
   - Track settlement success rates
   - Alert on settlement failures or significant discrepancies

### Example Settlement Flow

1. Exchange accepted a Credit Request User made for 10 BTC:
   - Exchange Lends 10 BTC in user master/funding account
   - WSP records a BTC CI of 10
2. User SELLS 10 BTC/USDt @ 60,000
3. Settlement process:
   - User withdraws 600,000 USDt anytime during the day
   - Exchange pulls 10 BTC from WSP into User's master/funding account
   - WSP changes BTC:CI value to 0
4. 10 BTC received into Master Funding get immediately offset from outstanding 10 BTC credit in Exchange's books
5. Final balances reconciled: BTC balance = 0, USDt = 0, all Asset CI = 0

## Event Handling Flow

REDIS Mirror uses Redis Streams for event handling, enabling real-time communication between components.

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


### Idempotency

Ensure all operations are idempotent to prevent duplicate processing:

1. Use unique request IDs for all operations
2. Check for existing processing markers before processing
3. Implement idempotent operations that can be safely retried

### Security

Implement security measures for all workflows:

1. Validate all incoming messages against security policies
2. Use ACLs to restrict access to streams and keys
3. Encrypt sensitive data in transit and at rest
4. Implement authentication and authorization for all operations


---

**Next:**
- Credit Management - Detailed information about credit management processes
- Settlement Process - Comprehensive guide to the settlement process
- Redis Keys - Reference for Redis key patterns
