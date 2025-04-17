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

