# Credit Inventory Management

This document explains how Credit Inventory (CI) is managed within REDIS Mirror to coordinate the amount of credit an Exchange has extended to a User, based on assets pledged at a Wallet Service Provider (WSP).

CI is not the Exchange’s internal credit record. The Exchange maintains its own proprietary ledger. Instead, CI is a Redis key written by the WSP only, reflecting the amount of credit the WSP believes the Exchange has granted. It is primarily used for reconciliation by the Exchange to confirm that both sides agree on the credit state.

## Process Summary: Credit Lifecycle

### 1. Pledge → Credit Creation

- The User (via the WSP) initiates a pledge of assets to a specific Exchange.
- The WSP publishes this as a Credit Request on a designated Redis Stream.
- The Exchange acknowledges the request, then accepts or rejects it (binary decision).
- If accepted, the Exchange updates its own internal credit system and responds via a designated Redis Stream.
- The WSP immediately records the accepted credit in the CI key.
- If rejected, no change is made to the CI key, and the User's pledged assets are unlocked by the WSP for User to use.

### 2. Un-Pledge → Credit Reduction

- The User (via the WSP) requests to un-pledge part or all of a prior accepted pledge.
- The WSP again uses the Credit Request Stream to publish this request.
- The Exchange acknowledges, then accepts or rejects the un-pledge request.
- If accepted, the WSP decreases the CI key value to match.
- If rejected, no change is made to the CI key, and the pledged funds remain locked at the WSP.

#### Credit Decrease Validation

For the Exchange to process a credit decrease request (negative delta), the following validation steps should be performed:

1. **Custodian Validation**: Is the "custodian" recognized and an approved pledgor?
2. **Account Validation**: Does the account "uid" relate to a regular User and is a master/funding account?
3. **Asset Validation**: Does the Exchange offer credit in that "asset"?
4. **Inventory Validation**: Is there enough real Inventory in target master account to support the CI decrease?

The Exchange should reject the request if there is insufficient inventory in the target account.

#### Response Format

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

#### Credit Decrease Processing

Once the Exchange has acknowledged a Credit Request message and then approved it as a decrease request, it must:

1. Remove from the target account UID an amount of asset equal to the CI decrease request
2. Simultaneously record the "loan repayment" in the Exchange's books to the value of the asset reduced
3. WSP updates the CI value accordingly

#### Important Rules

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

#### Implementation Example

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

At no point does the Exchange edit the CI key. It may read it only to compare with its own internal record.

## Redis Key Role and Ownership

| Key / Stream | Owner | Purpose |
|--------------|-------|---------|
| `custodian:{wspId}:user:{userId}:ci:{exchangeId}` | WSP only | CI Key: WSP’s view of granted credit |
| `credit_request` stream | WSP | Publishes pledge and un-pledge requests |
| `credit_response` stream | Exchange | Publishes credit acceptance or rejection |

The naming convention for the credit request stream specifies pledge or un-pledge type and metadata.

## Redis CI Key Example (Set by WSP)

### CI Created (Credit Accepted)

```bash
HSET custodian:acme:user:alice:ci:binance \
  asset_id "BTC" \
  amount "1.5" \
  updated_at "1680566410"
```

### CI Reduced (Un-Pledge Accepted)

```bash
HSET custodian:acme:user:alice:ci:binance \
  amount "0.5" \
  updated_at "1680566500"
```

## Exchange’s Role in CI Management

- Reads credit request events from the WSP’s stream.
- Makes an accept or reject decision — no partial credits.
- Updates its own internal credit record.
- Sends a response event over Redis stream.
- Reads CI key from Redis for reconciliation.

## Developer Guidance

| Action | By | Detail |
|--------|----|--------|
| Publish pledge / un-pledge request | WSP | Via Redis stream (`credit_request`) |
| Respond to request (accept/reject) | Exchange | Via Redis stream |
| Update CI key | WSP only | Only after Exchange accepts |
| Read CI key | Exchange only | For reconciliation |

## Design Principles

- Separation of responsibility: Only the WSP maintains the CI key.
- Binary control: The Exchange either fully accepts or rejects a request.
- Immutability of CI source: CI key reflects what WSP knows.
- Reconciliation: Exchange must verify if WSP's CI matches its internal credit allocation.

## See Also

- [Pledge Process](Pledge-Process)
- [Settlement Process](Settlement-Process)
- [Redis Key Standards](Redis-Key-Standards)
