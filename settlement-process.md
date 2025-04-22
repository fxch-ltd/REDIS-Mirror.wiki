# Settlement Process

This document describes the steps involved in the settlement process of Redis Mirror, following the conclusion of a day of User Exchange trading using his credited assets. It ensures that owed assets are transferred appropriately to Exchange and that records are kept and a new cycle can commence on a clean slate.

> 🔁 For end-to-end trading scenarios, see [Example Scenarios](example-scenarios).  
> 📊 For reconciliation logic, see [Credit Inventory Management](credit-inventory-management).

---

## Overview

Settlement in REDIS Mirror is a one-way on-chain operation, typically executed at the end of the trading day. This is due to the fact that Users are free to withdraw assets from Exchange at any time and should be responsible for doing so, following their own risk policies.
=> All balances on the User's Exchange account are theirs (including credited assets) and a available to withdraw anytime. The Pledged assets are "as-good-as-cash" and therefore guarantees the Exchange they will be recovered. 

Purpose of Settlement:

- Clear payment obligations between User and Exchange
- Account for (reduce) CI values accurately
- Ensure that [assets transferred] match [credit granted and used]

---

## Roles and Responsibilities

| Role     | Action |
|----------|--------|
| **Exchange** | Initiates the settlement based on internal credit records |
| **WSP**      | Executes transfers and updates the CI Keys accordingly |
| **User**   | Reconcile Exchange report and movements, file issue in case of discrepancy |

---

## Process Flow

```mermaid
sequenceDiagram
    participant Exchange
    participant Replica as Stream-Writeable Replica
    participant WSP_Redis as WSP Redis
    participant WSP
    participant Blockchain

    Exchange->>Exchange: Generate settlement report at EoD
    Exchange->>Replica: Write settlement report to stream
    WSP->>Replica: Read settlement report from stream
    WSP->>WSP_Redis: Update settlement status

    WSP->>Exchange: Transfer BOUGHT assets
    Exchange->>Exchange: Update funding balances
    WSP->>Blockchain: Withdraw BOUGHT assets
    Blockchain-->>WSP: Confirm withdrawal

    WSP->>Exchange: Deposit SOLD assets
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark entries as settled

    Exchange->>Replica: Write settlement completion to stream
    WSP->>Replica: Read settlement completion from stream
```

*Figure 5: Settlement process data flow*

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
    User->>Exchange: Sell 10 BTC for 800,000 USDT
    
    Note over User,Exchange: Settlement Process
    
    Exchange->>User: Withdraw 800,000 USDT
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

---

## Reconciliation (Post-Settlement)

Once settlement instructions are executed, both sides perform reconciliation to verify:

- All obligations were fulfilled
- Asset deltas match internal records

```mermaid
flowchart TD
    SETTLEMENT[Settlement Service] -->|"Settlement Data"| RECONCILIATION[Reconciliation Engine]
    RECONCILIATION -->|"Query"| INVENTORY[Credit Inventory]
    RECONCILIATION -->|"Query"| LEDGER[Ledger Entries]
    RECONCILIATION -->|"Verify"| CHECK{[assets - credits] >= 0}
    CHECK -->|"Yes"| COMPLETE[Mark Complete]
    CHECK -->|"No"| ALERT[Generate Alert]
```

*Figure 6: Reconciliation engine workflow – ⚠️ review diagram logic during schema audit*

---

## Key Notes

- Exchange is responsible for pulling assets owed by User from WSP, on-chain
- WSP is responsible for reducing CI in Redis
- All steps are logged for traceability

---

## Related Pages

- [Credit Inventory Management](credit-inventory-management)
- [Example Scenarios](example-scenarios)
- [Monitoring & Observability](monitoring-observability)
