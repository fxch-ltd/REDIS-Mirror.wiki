# REDIS Mirror Credit Management

This document explains the credit management processes in REDIS Mirror, including credit change requests, validation, and inventory management.

## Overview

Credit management in Redis Mirror allows Wallet Service Providers (WSPs) to request changes to a user's Credit Inventory (CI) on an Exchange. The Exchange validates these requests and applies the changes if approved.

```mermaid
flowchart TD
    A[Credit Management] --> B1[Credit Request]
    A --> B2[Validation]
    A --> B3[CI Processing]
    A --> B4[Settlement]
    
    B1 --> C1[Request Format]
    B1 --> C2[Request Channels]
    
    B2 --> D1[Increase Validation]
    B2 --> D2[Decrease Validation]
    
    B3 --> E1[CI Increase]
    B3 --> E2[CI Decrease]
    
    B4 --> F1[Automatic CI Decrease]
    B4 --> F2[Settlement Example]
```

## Credit Change Request Capture

The Exchange connects to the REDIS Mirror Replica and subscribes to the "Credit Request" Stream to receive credit change requests.

### Request Format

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

### Source of Requests

Credit change requests only originate from a known WSP/Custodian off-Exchange partner of the Exchange. Connections are controled and encrypted, IPs asre whitelisted and all security aspects are managed.


### Request Processing

The Exchange must acknowledge all messages on the Credit Request Stream to notify receipt (not approval) of the message.

```mermaid
sequenceDiagram
    participant WSP as WSP/FXCH
    participant Redis
    participant Exchange
    
    WSP->>Redis: Publish Credit Request (mirror:credit:request)
    Redis->>Exchange: Notify Credit Request
    Exchange->>Redis: Acknowledge receipt (not approval)
    Exchange->>Exchange: Validate Request
```

## Credit Increase Validation

For the Exchange to process a credit increase request (positive delta), the following validation steps should be performed:

1. **Custodian Validation**: Is the "custodian" recognized and an approved pledgor?
2. **Account Validation**: Does the account "uid" relate to a known Exchange User UID?
3. **Asset Validation**: Does the Exchange offer credit in that asset?
4. **Risk Validation**: Is the increase in Credit Inventory within the risk parameters agreed by the Exchange?
5. **Asset backing**: Does the wallet address contain at least the amount of assets requested in the "ci" field?

### Response Format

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

## Credit Decrease Validation

For the Exchange to process a credit decrease request (negative delta), the following validation steps should be performed:

1. **Custodian Validation**: Is the "custodian" recognized and an approved pledgor?
2. **Account Validation**: Does the account "uid" relate to a regular User and is a master/funding account?
3. **Asset Validation**: Does the Exchange offer credit in that "asset"?
4. **Inventory Validation**: Is there enough real Inventory in target master account to support the CI decrease?

The Exchange should obviously reject the request if there is insufficient inventory in the target account.

### Response Format

```json
{
  "custodian": "fireblocks", 
  "request_id": "12h456k89", 
  "uid": "295478", 
  "timestamp": 1723643156, 
  "asset": "usdt", 
  "c_change": "-200000", 
  "ci": "0", 
  "status": "rejected", 
  "reject_reason": "not enough inventory"
}
```

## Credit Increase Processing

Once the Exchange has acknowledged a Credit Request and approved an increase request, it must:

1. Credit the target account UID with the requested inventory
2. Simultaneously record the "loan" (Credit Inventory) in the Exchange's books to the value of the asset credited

The target UID will always be the Master Funding account of the customer.

```mermaid
sequenceDiagram
    participant WSP
    participant Exchange
    participant MasterFunding as Master Funding Account
    participant CILedger as Credit Inventory Ledger
    
    WSP->>Exchange: Credit Increase Request
    Exchange->>Exchange: Validate Request
    Exchange->>Exchange: Approve Request
    Exchange->>MasterFunding: Credit Assets
    Exchange->>CILedger: Record Credit Inventory
    Exchange->>WSP: Confirm Credit Increase
```

### Implementation Example

```
# User requests credit increase of 10 BTC
# Exchange validates and approves the request

# Step 1: Exchange credits the Master/Funding account
# (Exchange internal operation)

# Step 2: WSP Record the new Credit Inventory
HSET CI:295478:BTC timestamp "2023-04-04T12:00:00" amount 10.0

# Step 3: Confirm the credit increase
XADD mirror:credit:response * custodian ledger request_id 12h456k89 uid 295478 timestamp 1723643156 asset btc c_change +10.0 ci 10.0 status accepted reject_reason n.a.
```

## Credit Decrease Processing

Once the Exchange has acknowledged a Credit Request message and then approved it as a decrease request, it must:

1. Remove from the target account UID an amount of asset equal to the CI decrease request
2. Simultaneously record the "loan repayment" in the Exchange's books to the value of the asset reduced
3. WSP updates the CI value accordingly

### Important Rules

1. You can only decrease CI if there is enough Inventory in the master/funding target account
2. If a CI decrease request is superior to the asset Inventory in target account, it MUST be rejected



```mermaid
flowchart TD
    REQUEST[Credit Decrease Request] --> VALIDATE{Enough Inventory?}
    VALIDATE -->|No| REJECT[Reject Request]
    VALIDATE -->|Yes| COMPARE{Request > CI?}
    
    COMPARE -->|No| DECREASE[Decrease CI & Target Account]
    COMPARE -->|Yes| COMPLEX[Complex Processing]
    
    COMPLEX --> STEP1[Step 1: Decrease CI & Target Account by CI amount]
    STEP1 --> STEP2[Step 2: Transfer remaining from Target to Master Funding]
    
    DECREASE --> CONFIRM[Confirm Decrease]
    STEP2 --> CONFIRM
```

### Implementation Example

```
# User requests credit decrease of 5 BTC
# Exchange validates and approves the request

# Case 1: User has 5 BTC in master/funding account, CI is 10 BTC
# Step 1: Exchange Decrease account real balance, WSP reduces CI
HINCRBYFLOAT CI:295478:BTC amount -5.0
# (Exchange decrease its internal credit ledger and reconciles with CI)

# Step 2: Confirm the credit decrease
XADD mirror:credit:response * custodian fireblocks request_id 12h456k89 uid 295478 timestamp 1723643156 asset btc c_change -5.0 ci 5.0 status accepted reject_reason n.a.

```

## Automatic CI Decrease During Settlement

Settlements will always be made by Exchange pulling real assets into the Master Funding section of an account. The WSP will automatically decrease any CI balance with the amount of assets that gets pulled by Exchange in Master Funding.

Note: Pledge source vault should have a unique external whitelisted address being the User's Master/Funding account at the Exchange, ensuring safety for both User and Exchange.

### Rules

1. If the User deposits himself an asset in the Master/Funding account with an existing non-zero CI:
   - First decrease CI & Master Funding account Inventory in equal amounts
   - When CI reaches zero, the remaining deposit accumulates inventory in Master/Funding
2. If an asset CI is 0, any transfer into Master Funding behaves like a regular deposit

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

### Example

1. Exchange accepted a Credit Request User made for 10 BTC:
   - Exchange Lends 10 BTC in user Master Funding account
   - WSP records the BTC CI of 10
2. User SELLS 10 BTC/USDt @ 80,000
3. Settlement process:
   - User withdraws 800,000 USDt (anytime, no need to wait for EoD)
   - Exchange pulls 10 BTC via WSP API to Master/Funding account
4. 10 BTC received into Master Funding get immediately offset from outstanding 10 BTC CI
5. Final balances: BTC = 0 & USDt = 0, all Exchange CI = 0

```mermaid
sequenceDiagram
    participant User
    participant Exchange
    participant MasterFunding as Master Funding Account
    participant CILedger as Credit Inventory Ledger
    
    Exchange->>MasterFunding: Credit 10 BTC (from CI)
    Exchange->>CILedger: Record BTC CI = 10
    User->>Exchange: Sell 10 BTC for 600,000 USDT
    
    Note over User,Exchange: Settlement Process
    
    Exchange->>User: Withdraw 600,000 USDT
    User->>MasterFunding: Deposit 10 BTC
    MasterFunding->>CILedger: Automatic CI Reduction (10 BTC)
    CILedger->>CILedger: BTC CI = 0
```

### Implementation Example

```
# Initial state: User has CI of 10 BTC
HGET CI:295478:BTC amount
# Returns: "10.0"

# During settlement: 10 BTC is deposited to Master/Funding
# Exchange automatically reduces its credit record and WSP decreases CI to 0
HINCRBYFLOAT CI:295478:BTC amount -10.0

# Final state: CI is reduced to 0
HGET CI:295478:BTC amount
# Returns: "0.0"
```

## Integration Considerations

When implementing credit management in Redis Mirror:

1. **Performance**: Credit change requests should be processed with low latency
2. **Reliability**: Implement proper error handling and recovery mechanisms
3. **Monitoring**: Monitor credit changes and CI balances in real-time
4. **Auditing**: Maintain detailed audit logs of all credit operations
5. **Security**: Validate all credit requests against security policies

## Request and Response Flow

The complete credit request and response flow involves several steps:

```mermaid
sequenceDiagram
    participant WSP as WSP/FXCH
    participant Redis
    participant Exchange
    
    WSP->>Redis: Publish Credit Request (mirror:credit:request)
    Redis->>Exchange: Notify Credit Request
    Exchange->>Exchange: Validate Request (see criteria above)
    Exchange->>Redis: Publish Credit Response (mirror:credit:response)
    Redis->>WSP: Notify Credit Response
    
    alt Request Accepted
        Exchange->>Exchange: Update User Account and CI
        WSP->>WSP: Update local state
    else Request Rejected
        WSP->>WSP: Handle rejection
    end
```

---

**Next:**
- Settlement Process - Detailed information about the settlement process
- Integration Flows - Comprehensive guide to integration flows
- Redis Keys - Reference for Redis key patterns