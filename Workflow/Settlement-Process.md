# Redis Mirror Settlement Process

This document provides a comprehensive explanation of the settlement process in Redis Mirror. Settlement is a critical component of the system, ensuring that trading activity is properly reconciled and assets are transferred appropriately.

## Settlement Overview

Settlement in Redis Mirror occurs at the end of each trading day (typically 5pm New York time) and involves the reconciliation of all trading activity that has occurred during the day. The process ensures that assets are transferred appropriately between parties to fulfill obligations created during trading.

```mermaid
flowchart TD
    START[End of Trading Day] -->|"Trigger"| REPORT[Generate Settlement Report]
    REPORT -->|"Publish"| INITIATE[Initiate Settlement]
    INITIATE -->|"Process"| TRANSFER[Asset Transfers]
    TRANSFER -->|"Verify"| RECONCILE[Reconciliation]
    RECONCILE -->|"Complete"| END[Settlement Complete]
```

*Figure 1: High-level settlement process*

## End-of-Day (EoD) Process

### Timing and Triggers

The End-of-Day (EoD) process is typically triggered at a predetermined time, usually 5pm New York time. This time is configurable and can be adjusted based on the specific requirements of the exchange and its users.

```mermaid
sequenceDiagram
    participant Clock as System Clock
    participant Scheduler as Settlement Scheduler
    participant Settlement as Settlement System
    
    Clock->>Scheduler: 5:00pm New York Time
    Scheduler->>Settlement: Trigger EoD Settlement
    Settlement->>Settlement: Begin Settlement Process
```

*Figure 2: Settlement timing and triggers*

### Settlement Window

The settlement process operates within a defined window, typically 2 hours from the EoD trigger. This window provides sufficient time for all settlement activities to be completed while ensuring that the process is completed in a timely manner.

```mermaid
flowchart LR
    subgraph "Settlement Window (2 hours)"
        REPORT[Generate Report]
        TRANSFER[Asset Transfers]
        RECONCILE[Reconciliation]
        COMPLETE[Completion]
    end
    
    REPORT --> TRANSFER --> RECONCILE --> COMPLETE
```

*Figure 3: Settlement window*

## Settlement Report Generation

### Report Contents

The settlement report contains a comprehensive summary of all trading activity for the day, including:

1. **Net Positions**: The net position for each user and asset
2. **Bought Assets**: Assets that were bought during the day
3. **Sold Assets**: Assets that were sold during the day
4. **Derivatives P&L**: Profit and loss from derivatives trading
5. **Fees**: Any fees incurred during trading
6. **EoD Prices**: Official end-of-day prices used for marking-to-market

```mermaid
flowchart TD
    LEDGER[Ledger Entries] -->|"Query"| REPORT[Settlement Report]
    TRADES[Trading Activity] -->|"Query"| REPORT
    POSITIONS[Current Positions] -->|"Query"| REPORT
    PRICES[EoD Prices] -->|"Query"| REPORT
    
    REPORT -->|"Contains"| NET[Net Positions]
    REPORT -->|"Contains"| BOUGHT[Bought Assets]
    REPORT -->|"Contains"| SOLD[Sold Assets]
    REPORT -->|"Contains"| PNL[Derivatives P&L]
    REPORT -->|"Contains"| FEES[Fees]
```

*Figure 4: Settlement report contents*

### Report Generation Process

The report generation process involves querying various systems to gather the necessary data and then processing this data to produce the settlement report.

```mermaid
sequenceDiagram
    participant Settlement as Settlement System
    participant Ledger as Ledger System
    participant Trading as Trading System
    participant Pricing as Pricing System
    participant Redis
    
    Settlement->>Ledger: Query unsettled entries
    Ledger->>Settlement: Return unsettled entries
    
    Settlement->>Trading: Query trading activity
    Trading->>Settlement: Return trading activity
    
    Settlement->>Pricing: Query EoD prices
    Pricing->>Settlement: Return EoD prices
    
    Settlement->>Settlement: Process data
    Settlement->>Settlement: Generate report
    
    Settlement->>Redis: Publish settlement report
```

*Figure 5: Report generation process*

## 1:1 Off-Exchange Settlement Process

The 1:1 Off-Exchange settlement process involves direct settlement between the WSP and the exchange.

### Complete Settlement Flow

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    participant User
    participant Blockchain
    
    Exchange->>Exchange: Generate settlement report
    Exchange->>Redis: Publish settlement report
    Redis->>WSP: Forward settlement report
    WSP->>User: Notify settlement initiated
    
    WSP->>Exchange: Transfer BOUGHT assets to funding
    Exchange->>Exchange: Update funding balances
    WSP->>User: Withdraw BOUGHT assets to exit address
    WSP->>Blockchain: Submit withdrawal transaction
    Blockchain->>Blockchain: Confirm transaction
    
    Note over WSP,Blockchain: Wait for blockchain confirmation
    
    WSP->>Exchange: Deposit SOLD assets to funding
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark ledger entries as settled
    
    Exchange->>Redis: Publish settlement completion
    Redis->>WSP: Forward settlement completion
    WSP->>User: Notify settlement completed
```

*Figure 6: 1:1 Off-Exchange complete settlement flow*

### Asset Transfer Sequence

The asset transfer sequence is critical to the settlement process and follows a specific order to ensure that all obligations are fulfilled correctly.

```mermaid
flowchart TD
    REPORT[Settlement Report] -->|"Trigger"| BOUGHT[Transfer BOUGHT Assets]
    BOUGHT -->|"Complete"| WITHDRAW[Withdraw to Exit Address]
    WITHDRAW -->|"Confirm"| SOLD[Transfer SOLD Assets]
    SOLD -->|"Complete"| DECREASE[Decrease Credit Inventory]
    DECREASE -->|"Complete"| MARK[Mark as Settled]
```

*Figure 7: Asset transfer sequence*

### Credit Inventory Reduction

As assets are deposited during settlement, the Credit Inventory is automatically reduced to reflect the fulfillment of obligations.

```mermaid
flowchart LR
    DEPOSIT[Asset Deposit] -->|"Trigger"| FIND[Find Credit Inventory]
    FIND -->|"Update"| REDUCE[Reduce Credit Inventory]
    REDUCE -->|"Verify"| CHECK{[assets - credits] >= 0}
    CHECK -->|"Yes"| SETTLED[Mark as Settled]
    CHECK -->|"No"| ALERT[Generate Alert]
```

*Figure 8: Credit Inventory reduction process*

## End-of-Day Settlement via Streams

Redis Mirror uses Redis Streams for efficient and reliable communication during the settlement process. This approach provides a durable, append-only log that ensures all settlement messages are properly delivered and processed.

### Settlement Stream Communication

```mermaid
sequenceDiagram
    participant Exchange
    participant Replica as Stream-Writeable Replica
    participant WSP
    participant User
    
    Note over Exchange: End of Day Processing
    Exchange->>Exchange: Generate settlement report for each user
    
    loop For each user
        Exchange->>Replica: XADD settlement:{user_id} * type settlement report_id {report_id} timestamp {timestamp} data {settlement_data}
    end
    
    WSP->>Replica: XREAD BLOCK 0 STREAMS settlement:{user_id} $
    Replica->>WSP: Return settlement stream entries
    
    WSP->>WSP: Process settlement reports
    WSP->>User: Notify settlement initiated
    
    WSP->>Exchange: Transfer BOUGHT assets
    Exchange->>Exchange: Update funding balances
    
    WSP->>Exchange: Transfer SOLD assets after confirmation
    Exchange->>Exchange: Decrease Credit Inventory (CI:{user_id}:{asset})
    
    Exchange->>Replica: XADD settlement:{user_id} * type confirmation settlement_id {settlement_id} status completed
    WSP->>Replica: Receive settlement completion confirmation
    WSP->>User: Notify settlement completed
```

*Figure 9: End-of-Day settlement process via streams*

### Settlement Stream Data Format

The settlement stream uses a standardized data format to ensure consistent processing:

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

### Stream Commands for Settlement

The Exchange and WSP use specific Redis commands to interact with the settlement streams:

```
# Exchange publishing settlement report
XADD settlement:user123 * type settlement report_id settlement-20250404-user123 timestamp 1712224800 data "{...}"

# WSP subscribing to settlement streams
XREAD BLOCK 0 STREAMS settlement:user123 $

# Exchange confirming settlement completion
XADD settlement:user123 * type confirmation settlement_id settlement-20250404-user123 status completed
```

## Settlement Reply Process

The Exchange provides acknowledgment and status updates for settlements through a dedicated reply mechanism.

### Settlement Reply Types

Redis Mirror supports two types of settlement replies:

1. **Individual Settlement Responses**: Detailed responses for each settlement request
2. **Batch Settlement Acknowledgments**: Aggregated status for all settlements processed in a batch (typically daily)

```mermaid
flowchart TD
    A[Settlement Reply Types] --> B1[Individual Responses]
    A --> B2[Batch Acknowledgments]
    
    B1 --> C1[Per-Settlement Details]
    B1 --> C2[Asset-Level Status]
    
    B2 --> D1[Daily Summary]
    B2 --> D2[Discrepancy Reports]
```

### Individual Settlement Response Flow

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    
    Note over Exchange: Process Individual Settlement
    Exchange->>Exchange: Verify settlement completion
    Exchange->>Redis: XADD mirror:settlement:individual:response * settlement_id {id} status {status} ...
    Redis->>WSP: Deliver individual settlement response
    WSP->>WSP: Update settlement status
    WSP->>WSP: Reconcile settled assets
```

### Batch Settlement Acknowledgment Flow

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    
    Note over Exchange: End of Settlement Window
    Exchange->>Exchange: Aggregate all settlements
    Exchange->>Exchange: Identify discrepancies
    Exchange->>Redis: XADD mirror:settlement:batch:response * batch_id {id} status {status} ...
    Redis->>WSP: Deliver batch settlement response
    WSP->>WSP: Update all settlement statuses
    WSP->>WSP: Process discrepancy reports
```

### Settlement Status Types

| Status | Description |
|--------|-------------|
| `completed` | Settlement fully processed with all assets transferred |
| `partial` | Settlement partially processed with some assets transferred |
| `rejected` | Settlement rejected entirely |
| `pending` | Settlement in progress |

### Discrepancy Handling

When the Exchange identifies discrepancies between expected and actual settled amounts:

1. The discrepancy is reported in the settlement response
2. Details include the asset, expected amount, actual amount, and reason
3. WSP must acknowledge and reconcile the discrepancy
4. Additional settlement requests may be required to resolve the discrepancy

### Settlement Reply Commands

```
# Exchange publishing individual settlement response
XADD mirror:settlement:individual:response * settlement_id settlement-20250404-user123 status completed assets_settled "[{\"asset\":\"BTC\",\"expected\":\"0.5\",\"actual\":\"0.5\",\"status\":\"settled\"}]"

# Exchange publishing batch settlement response
XADD mirror:settlement:batch:response * batch_id settlement-batch-20250404 status completed total_settlements 15 summary "{\"assets_settled\":[{\"asset\":\"BTC\",\"total_amount\":\"25.5\"}]}"

# WSP subscribing to settlement response streams
XREAD BLOCK 0 STREAMS mirror:settlement:individual:response mirror:settlement:batch:response $ $
```

### Credit Inventory Updates During Settlement

During the settlement process, Credit Inventory (CI) keys are updated to reflect the fulfillment of obligations:

```
# Initial Credit Inventory state before settlement
HGETALL CI:user123:BTC
1) "timestamp"
2) "2025-04-04T12:00:00Z"
3) "amount"
4) "-4.0"  # User owes 4 BTC

# WSP deposits 4 BTC to fulfill obligation
# Exchange updates Credit Inventory
HINCRBYFLOAT CI:user123:BTC amount 4.0  # Reduces obligation to 0

# Verify settlement completion
HGETALL CI:user123:BTC
1) "timestamp"
2) "2025-04-04T17:30:00Z"
3) "amount"
4) "0.0"  # Obligation fulfilled
```

## Reconciliation Process

The reconciliation process ensures that all settlement activities have been completed correctly and that all obligations have been fulfilled.

### Reconciliation Checks

```mermaid
flowchart TD
    SETTLEMENT[Settlement Data] -->|"Input"| RECONCILE[Reconciliation Engine]
    INVENTORY[Credit Inventory] -->|"Input"| RECONCILE
    LEDGER[Ledger Entries] -->|"Input"| RECONCILE
    
    RECONCILE -->|"Check"| ASSETS[Asset Balance Check]
    RECONCILE -->|"Check"| CREDITS[Credit Inventory Check]
    RECONCILE -->|"Check"| ENTRIES[Ledger Entry Check]
    
    ASSETS -->|"Verify"| CONDITION{[assets - credits] >= 0}
    CONDITION -->|"Yes"| COMPLETE[Mark as Complete]
    CONDITION -->|"No"| ALERT[Generate Alert]
```

*Figure 10: Reconciliation checks*

### Settlement Verification

The settlement verification process confirms that all settlement activities have been completed correctly.

```mermaid
sequenceDiagram
    participant Exchange
    participant Reconciliation as Reconciliation Engine
    participant Reporting as Reporting System
    
    Exchange->>Reconciliation: Request settlement verification
    Reconciliation->>Reconciliation: Verify asset balances
    Reconciliation->>Reconciliation: Verify credit inventory
    Reconciliation->>Reconciliation: Verify ledger entries
    
    alt All Checks Pass
        Reconciliation->>Exchange: Confirm settlement complete
        Exchange->>Reporting: Record settlement completion
    else Checks Fail
        Reconciliation->>Exchange: Report reconciliation issues
        Exchange->>Exchange: Generate alerts
        Exchange->>Exchange: Initiate recovery procedures
    end
```

*Figure 11: Settlement verification process*

## Exception Handling

Exception handling is a critical component of the settlement process, ensuring that any issues are identified and addressed promptly.

### Common Settlement Exceptions

```mermaid
flowchart TD
    EXCEPTION[Settlement Exception] -->|"Type"| INSUFFICIENT[Insufficient Assets]
    EXCEPTION -->|"Type"| TIMEOUT[Settlement Timeout]
    EXCEPTION -->|"Type"| MISMATCH[Balance Mismatch]
    EXCEPTION -->|"Type"| FAILURE[Transfer Failure]
    
    INSUFFICIENT -->|"Handle"| ALERT1[Generate Alert]
    TIMEOUT -->|"Handle"| ALERT2[Generate Alert]
    MISMATCH -->|"Handle"| ALERT3[Generate Alert]
    FAILURE -->|"Handle"| ALERT4[Generate Alert]
    
    ALERT1 -->|"Initiate"| RECOVERY1[Recovery Procedure]
    ALERT2 -->|"Initiate"| RECOVERY2[Recovery Procedure]
    ALERT3 -->|"Initiate"| RECOVERY3[Recovery Procedure]
    ALERT4 -->|"Initiate"| RECOVERY4[Recovery Procedure]
```

*Figure 12: Common settlement exceptions*

### Recovery Procedures

Recovery procedures are designed to address settlement exceptions and ensure that the settlement process can be completed successfully.

```mermaid
sequenceDiagram
    participant Exchange
    participant WSP
    participant User
    
    Exchange->>Exchange: Detect settlement exception
    Exchange->>Exchange: Generate alert
    Exchange->>WSP: Notify of settlement exception
    WSP->>User: Notify of settlement exception
    
    alt Insufficient Assets
        User->>WSP: Top up assets
        WSP->>Exchange: Retry settlement
    else Transfer Failure
        WSP->>WSP: Investigate transfer failure
        WSP->>Exchange: Retry transfer
    else Balance Mismatch
        Exchange->>Exchange: Investigate mismatch
        Exchange->>WSP: Request reconciliation
        WSP->>Exchange: Provide reconciliation data
        Exchange->>Exchange: Resolve mismatch
    else Settlement Timeout
        Exchange->>Exchange: Extend settlement window
        Exchange->>WSP: Notify of extended window
        WSP->>Exchange: Complete settlement within extended window
    end
    
    Exchange->>Exchange: Verify settlement completion
    Exchange->>WSP: Confirm settlement complete
    WSP->>User: Notify settlement complete
```

*Figure 13: Recovery procedures*

## Compliance Requirements

Compliance requirements are an important aspect of the settlement process, ensuring that all activities are conducted in accordance with regulatory requirements.

### Settlement Reporting

```mermaid
flowchart TD
    SETTLEMENT[Settlement Data] -->|"Input"| REPORTING[Compliance Reporting]
    REPORTING -->|"Generate"| DAILY[Daily Settlement Report]
    REPORTING -->|"Generate"| MONTHLY[Monthly Summary Report]
    REPORTING -->|"Generate"| AUDIT[Audit Trail]
    
    DAILY -->|"Submit"| REGULATOR[Regulator]
    MONTHLY -->|"Submit"| REGULATOR
    AUDIT -->|"Available for"| INSPECTION[Regulatory Inspection]
```

*Figure 14: Settlement reporting*

### Record Keeping

Record keeping requirements ensure that all settlement activities are properly documented and can be audited as needed.

```mermaid
flowchart TD
    SETTLEMENT[Settlement Data] -->|"Store"| DATABASE[Settlement Database]
    DATABASE -->|"Retain"| DAILY[Daily Records - 7 years]
    DATABASE -->|"Retain"| MONTHLY[Monthly Summaries - 7 years]
    DATABASE -->|"Retain"| AUDIT[Audit Trails - 7 years]
    
    DAILY -->|"Available for"| INSPECTION[Regulatory Inspection]
    MONTHLY -->|"Available for"| INSPECTION
    AUDIT -->|"Available for"| INSPECTION
```

*Figure 15: Record keeping*

## Settlement Timing Considerations

Settlement timing is an important consideration in the Redis Mirror system, ensuring that all activities are completed within the appropriate timeframes.

### Time Zones and Trading Hours

```mermaid
flowchart TD
    TIMEZONE[Time Zone] -->|"Determine"| EOD[End of Day Time]
    TRADING[Trading Hours] -->|"Determine"| EOD
    EOD -->|"Trigger"| SETTLEMENT[Settlement Process]
    SETTLEMENT -->|"Complete within"| WINDOW[Settlement Window]
```

*Figure 16: Time zones and trading hours*

### Settlement Calendar

The settlement calendar defines when settlement occurs and may exclude certain days (e.g., weekends, holidays).

```mermaid
flowchart TD
    CALENDAR[Settlement Calendar] -->|"Includes"| BUSINESS[Business Days]
    CALENDAR -->|"Excludes"| WEEKEND[Weekends]
    CALENDAR -->|"Excludes"| HOLIDAY[Holidays]
    
    BUSINESS -->|"Trigger"| SETTLEMENT[Settlement Process]
    WEEKEND -->|"No Settlement"| NEXT[Next Business Day]
    HOLIDAY -->|"No Settlement"| NEXT
    
    NEXT -->|"Trigger"| SETTLEMENT
```

*Figure 17: Settlement calendar*

## Multi-Day Settlement Considerations

In some cases, settlement may span multiple days, particularly for cross-border transactions or when dealing with different asset types.

### Multi-Day Settlement Flow

```mermaid
sequenceDiagram
    participant Day1 as Day 1
    participant Day2 as Day 2
    participant Exchange
    participant WSP
    
    Day1->>Exchange: Trigger settlement for Tier 1 assets
    Exchange->>WSP: Settle Tier 1 assets
    WSP->>Exchange: Confirm Tier 1 settlement
    
    Day2->>Exchange: Trigger settlement for Tier 2 assets
    Exchange->>WSP: Settle Tier 2 assets
    WSP->>Exchange: Confirm Tier 2 settlement
    
    Exchange->>Exchange: Mark all settlement complete
```

*Figure 18: Multi-day settlement flow*

## Settlement Performance Considerations

Settlement performance is critical to ensuring that the process completes within the designated window and that all participants have a good experience.

### Performance Metrics

```mermaid
flowchart TD
    PERFORMANCE[Settlement Performance] -->|"Measure"| DURATION[Settlement Duration]
    PERFORMANCE -->|"Measure"| THROUGHPUT[Transaction Throughput]
    PERFORMANCE -->|"Measure"| LATENCY[Processing Latency]
    PERFORMANCE -->|"Measure"| SUCCESS[Success Rate]
    
    DURATION -->|"Target"| D_TARGET[< 2 hours]
    THROUGHPUT -->|"Target"| T_TARGET[> 1000 tx/min]
    LATENCY -->|"Target"| L_TARGET[< 100ms]
    SUCCESS -->|"Target"| S_TARGET[> 99.9%]
```

*Figure 19: Performance metrics*

### Optimization Strategies

```mermaid
flowchart TD
    OPTIMIZATION[Optimization Strategies] -->|"Strategy"| BATCH[Batch Processing]
    OPTIMIZATION -->|"Strategy"| PARALLEL[Parallel Processing]
    OPTIMIZATION -->|"Strategy"| PRIORITIZE[Asset Prioritization]
    OPTIMIZATION -->|"Strategy"| CACHE[Caching]
    
    BATCH -->|"Improves"| THROUGHPUT[Transaction Throughput]
    PARALLEL -->|"Improves"| DURATION[Settlement Duration]
    PRIORITIZE -->|"Improves"| SUCCESS[Success Rate]
    CACHE -->|"Improves"| LATENCY[Processing Latency]
```

*Figure 20: Optimization strategies*

## Summary

The Redis Mirror settlement process is a critical component of the system, ensuring that all trading activity is properly reconciled and that assets are transferred appropriately. Key aspects of the process include:

1. **End-of-Day Trigger**: Settlement is typically triggered at 5pm New York time
2. **Settlement Window**: The process operates within a defined window, typically 2 hours
3. **Report Generation**: A comprehensive settlement report is generated for each user
4. **Asset Transfers**: Assets are transferred in a specific sequence to fulfill obligations
5. **Credit Inventory Reduction**: As assets are deposited, the Credit Inventory is reduced
6. **Reconciliation**: The process ensures that all obligations are fulfilled
7. **Exception Handling**: Procedures are in place to address any issues that arise
8. **Compliance**: The process meets regulatory requirements for reporting and record keeping

By following this process, Redis Mirror ensures that all trading activity is properly settled and that all participants have a clear understanding of their obligations and the status of their settlements.

---

**Next:**
- [Integration Flows](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Integration-Flows) - Detailed information about integration workflows
- [Error Handling](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Error-Handling) - Comprehensive guide to error handling in Redis Mirror