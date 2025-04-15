# REDIS Mirror Core Concepts

This document explains the fundamental concepts that underpin the Redis Mirror standard. Understanding these core concepts is essential for implementing and working with Redis Mirror effectively.

## Credit Inventory (CI)

The foundation of Redis Mirror is the concept of Credit Inventory (CI), which represents a temporary "loan" that an exchange provides to users while waiting for deferred settlement. In the case of the off-Exchange model, the loan is backed 1:1 by an existing asset locked to the exclusive benefit of the Exchange.
The WSP/Custodian guarantees the application of rules to enforce the access and control of the locked funds.

### Key Characteristics of Credit Inventory

- **Double-Entry Accounting**: CI is recorded to represent double-entry accounting principles
- **Asset-Specific**: Each asset type has its own CI tracking value
- **Time-Bound**: Used CI is expected to be settled at the end of each trading day
- **"Guaranteed by"**: In the off-Exchange model, CI is backed by assets pledged (locked) at WSP/Custodian

```mermaid
flowchart TD
    P[Pledge] -->|Credits| UA[User Account]
    P -->|Debits| CI[Credit Inventory]
    
    S[Settlement] -->|Debits| UA
    S -->|Credits| CI
```

*Figure 1: Double-entry accounting for Credit Inventory*

### Credit Inventory in Action

User pledges assets through WSP:
1. The WSP sends a Credit Request referring to the assets locked
1. If accepted, Exchange credits User's account with real assets in equivalent amount
2. Exchange records internally the corresponding credit given, Credit Inventory reflects the same
3. Real assets credited and CI entry track the credit relationship

Settlement:
1. Exchange pulls assets from WSP
2. WSP reduces Credit Inventory accordingly (Exchange as well internally when transfer confirmed)
3. Credit cycle is complete (CI = Real inventory)

## Pledge Model

The pledge model allows users to designate assets held at a WSP for use in trading on a specified Exchange without prior transfer (no pre-funding). Exchange accepts to "loan" assets as it trusts the WSP systems to reserve funds for its exclusive use.

### Pledge Process

```mermaid
sequenceDiagram
    participant User
    participant WSP as Wallet Service Provider
    participant Redis
    participant Exchange
    
    User->>WSP: Request pledge of assets
    WSP->>WSP: Lock assets in dedicated vault
    WSP->>Redis: Publish pledge request
    Redis->>Exchange: Notify of pledge request
    Exchange->>Redis: Send ack/nack
    Redis->>WSP: Relay ack/nack
    
    alt Pledge Accepted
        Exchange->>Exchange: Credit User's funding account
        Exchange->>Exchange: Record double-entry CI
        WSP->>User: Confirm pledge accepted
    else Pledge Rejected
        WSP->>WSP: Unlock assets
        WSP->>User: Notify pledge rejected
    end
```

*Figure 2: Pledge process sequence*

### "Lobster Basket" Security Pattern

The pledge model implements a "lobster basket" security pattern for asset vaults:
- Funds designated to pledge fall irrevocably under the Pledge policies
- Users cannot remove/dispose of pledged assets without WSP/Pledgee permission
- Exchange can call on assets pledged unconditionally
- Model reproduces existing standard TradFi pledge agreements

## Settlement Workflows

Settlement is the process of resetting the loans that Exchange extended by transferring locked assets to fulfill obligations created during trading (SOLD assets).

### Settlement Process

```mermaid
sequenceDiagram
    title Redis Mirror Settlement Process
    participant Exchange
    participant Redis
    participant WSP
    participant User
    
    Exchange->>Exchange: Generate settlement report at EoD
    Exchange->>Redis: Publish settlement report
    Redis->>WSP: Forward settlement report
    WSP->>User: Notify settlement initiated
    
    WSP->>Exchange: Transfer BOUGHT assets to funding
    Exchange->>Exchange: Update funding balances
    WSP->>User: Withdraw BOUGHT assets to exit address
    
    WSP->>Exchange: Deposit SOLD assets to funding
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark ledger entries as settled
    
    Exchange->>Redis: Publish settlement completion
    Redis->>WSP: Forward settlement completion
    WSP->>User: Notify settlement completed
```

*Figure 3: Settlement process sequence*

### Settlement Reconciliation Pattern

```mermaid
flowchart LR
    A[Assets] -->|Compare| C[Credits]
    A -->|"≥"| CHECK{Valid?}
    C -->|Compare| CHECK
    CHECK -->|Yes| SETTLED[Mark Settled]
    CHECK -->|No| ALERT[Generate Alert]
```

*Figure 4: Settlement obligations calc.*

Settlement obligations:
- Compare User's actual asset balances against Credit Inventory
- Identify owed amounts at agreed settlement time: [assets - credits]
- Record and report settlement complete when all owed asset transfers are complete
- Generate alerts and manage unresolved discrepancies

## "Mirroring" Concept

REDIS Mirror uses Redis distributed cache technology to synchronize state between systems allowing both Exchange and WSP to read and write locally.
The WSP operates a Redis master, the Exchange operates on a Redis replica installed in it's own AWS zone.

### Mirror State Pattern

```mermaid
flowchart LR
    WS[WSP State] -->|Reflected via Redis| ES[Exchange State]
```

*Figure 5: Mirror state pattern*

Key aspects of the mirroring concept:
- Asset balances at WSP are reflected ("mirrored") at Exchange
- The state is kept in sync through Redis cache updates
- This allows for a non-custodial approach where assets remain at the WSP but can be used for trading

### Redis as Communication Layer

Redis serves as the communication layer between participants, offering:
- **Reliability**: Rock solid replication and persistence capabilities
- **Performance**: High-throughput, low-latency communication
- **Simplicity**: Well-understood technology with broad adoption
- **Flexibility**: Support for various data structures and patterns

### Standardized Key Structure

REDIS Mirror uses a key structure convention:

```
custodian:uid:assetid:chainid:b_address:c_requestid:c_request:ci
```

This structure:
- Enables consistent access patterns across implementations
- Makes integration straightforward for Exchanges
- Provides clear namespace separation
- Eliminates the need for complex mappings


## Publish-Subscribe Pattern

REDIS Mirror leverages the publish-subscribe pattern for communication between participants:

```mermaid
flowchart LR
    WSP[Wallet Service Provider] -->|Publishes| REDIS[Redis Cache]
    REDIS -->|Notifies| EXCHANGE[Exchange]
    EXCHANGE -->|Responds| REDIS
    REDIS -->|Notifies| WSP
```

*Figure 7: Publish-subscribe pattern*

This pattern enables:
- Real-time updates of credit and balance information
- Loose coupling between systems
- Scalable communication architecture
- Event-driven processing

## Credit control Pattern

```mermaid
flowchart TD
    REQ[Credit Request] --> VALID{Validation}
    VALID -->|Within Limits| ACCEPT[Accept]
    VALID -->|Exceeds Limits| REJECT[Reject]
```

*Figure 8: Credit limit pattern*

The system can enforce Credit limits through:
- Validation by Exchange of all credit increase requests
- Rejection of requests exceeding agreed limits
- Immediate processing of credit decrease requests
- Regular review of established limits

## Connector Pattern for Multiple Participants

```mermaid
flowchart TD
    REDIS[Redis Cache] --> EX1[Exchange 1]
    REDIS --> EX2[Exchange 2]
    REDIS --> EX3[Exchange 3]
    
    REDIS --> WSP1[WSP 1]
    REDIS --> WSP2[WSP 2]
    
    REDIS --> FXCH[FXCH]
```

*Figure 9: Connector pattern*

Redis Mirror acts as a connector that enables:
- Many-to-many relationships between exchanges and WSPs
- Standardized communication across all participants
- Easy addition of new participants using the same protocol

## Summary

These core concepts form the foundation of the Redis Mirror standard:

1. **Credit Inventory (CI)**: The accounting mechanism for tracking credit relationships
2. **Pledge Model**: The approach for securing assets while enabling trading
3. **Settlement Workflows**: The processes for reconciling trading activity
4. **Redis mirroring**: The technology for synchronizing state between systems
6. **Publish-Subscribe Pattern**: The communication model for real-time updates
7. **Credit Limit Pattern**: The approach for managing risk
8. **Connector Pattern**: The architecture for multi-participant integration

Understanding these concepts provides the foundation for implementing and working with Redis Mirror effectively.

---

**Next:**
- Business Benefits - Explore the business advantages of Redis Mirror
- 1:1 Off-Exchange Model - Learn about the basic implementation model