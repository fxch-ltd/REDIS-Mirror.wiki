# Redis Mirror Core Concepts

This document explains the fundamental concepts that underpin the Redis Mirror standard. Understanding these core concepts is essential for implementing and working with Redis Mirror effectively.

## Credit Inventory (CI)

The foundation of Redis Mirror is the concept of Credit Inventory (CI), which represents a temporary "loan" that an exchange provides to users while waiting for deferred settlement.

### Key Characteristics of Credit Inventory

- **Double-Entry Accounting**: CI is recorded using double-entry accounting principles
- **Asset-Specific**: Each asset type has its own CI tracking
- **Time-Bound**: CI is typically settled at the end of a trading day
- **Guaranteed by Pledge**: CI is backed by assets pledged at a WSP

```mermaid
flowchart TD
    P[Pledge] -->|Credits| UA[User Account]
    P -->|Debits| CI[Credit Inventory]
    
    S[Settlement] -->|Debits| UA
    S -->|Credits| CI
```

*Figure 1: Double-entry accounting for Credit Inventory*

### Credit Inventory in Action

When a user pledges assets through their WSP:
1. The exchange credits the user's account with the pledged amount
2. The exchange records a corresponding debit in the Credit Inventory
3. This creates a balanced ledger entry that tracks the credit relationship

During settlement:
1. The WSP transfers assets to the exchange
2. The exchange reduces the Credit Inventory accordingly
3. This completes the credit cycle

## Pledge Model

The pledge model allows users to designate assets held at a WSP for use in trading without transferring them to the exchange.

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
- Users cannot remove pledged assets without WSP/FXCH permission
- Exchanges/FXCH can call on pledges unconditionally
- This creates a secure, one-way commitment that protects all parties

## Settlement Workflows

Settlement is the process of reconciling trading activity by transferring actual assets to fulfill obligations created during trading.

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

*Figure 4: Settlement reconciliation pattern*

Settlement reconciliation follows a strict pattern:
- Compare actual assets against credit inventory
- Verify that [assets - credits] ≥ 0 for each asset
- Mark entries as settled when condition is met
- Generate alerts for unresolved discrepancies

## Redis Mirroring Concept

The Redis Mirror standard uses Redis distributed cache technology to synchronize state between systems.

### Mirror State Pattern

```mermaid
flowchart LR
    WS[WSP State] -->|Reflected via Redis| ES[Exchange State]
```

*Figure 5: Mirror state pattern*

Key aspects of the mirroring concept:
- Asset balances at WSPs are reflected ("mirrored") at exchanges
- The state is kept in sync through Redis cache updates
- This allows for a non-custodial approach where assets remain at the WSP but can be used for trading

### Redis as Communication Layer

Redis serves as the communication layer between participants, offering:
- **Performance**: High-throughput, low-latency communication
- **Simplicity**: Well-understood technology with broad adoption
- **Flexibility**: Support for various data structures and patterns
- **Reliability**: Robust replication and persistence capabilities

### Standardized Key Structure

Redis Mirror uses a standardized key structure:

```
custodian:uid:assetid:chainid:b_address:c_requestid:c_request:ci
```

This structure:
- Enables consistent access patterns across implementations
- Makes integration straightforward for exchanges
- Provides clear namespace separation
- Eliminates the need for complex mappings

## Cross-Exchange Unification

The FXCH leveraged model extends Redis Mirror to support unified accounts across multiple exchanges.

### Unified Account Model

```mermaid
flowchart TD
    FXCH[FXCH] -->|Credit Request| EX1[Exchange 1]
    FXCH -->|Credit Request| EX2[Exchange 2]
    FXCH -->|Credit Request| EX3[Exchange 3]
    
    USER[User] -->|Pledge| FXCH
    
    EX1 -->|Trading| USER
    EX2 -->|Trading| USER
    EX3 -->|Trading| USER
    
    FXCH -->|Settlement| EX1
    FXCH -->|Settlement| EX2
    FXCH -->|Settlement| EX3
```

*Figure 6: Unified account model*

Key aspects of cross-exchange unification:
- FXCH acts as an intermediary between users and multiple exchanges
- Portfolio margin calculations determine credit allocation across venues
- Centralized settlement process simplifies reconciliation
- Users benefit from capital efficiency across trading venues

## Publish-Subscribe Pattern

Redis Mirror leverages the publish-subscribe pattern for communication between participants:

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

## Credit Limit Pattern

```mermaid
flowchart TD
    REQ[Credit Request] --> VALID{Validation}
    VALID -->|Within Limits| ACCEPT[Accept]
    VALID -->|Exceeds Limits| REJECT[Reject]
```

*Figure 8: Credit limit pattern*

The system enforces credit limits through:
- Validation of all credit increase requests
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
4. **Redis Mirroring**: The technology for synchronizing state between systems
5. **Cross-Exchange Unification**: The extension for unified accounts across venues
6. **Publish-Subscribe Pattern**: The communication model for real-time updates
7. **Credit Limit Pattern**: The approach for managing risk
8. **Connector Pattern**: The architecture for multi-participant integration

Understanding these concepts provides the foundation for implementing and working with Redis Mirror effectively.

---

**Next:**
- [Business Benefits](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Overview-Business-Benefits) - Explore the business advantages of Redis Mirror
- [1:1 Off-Exchange Model](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Models/1-1-Off-Exchange-Model) - Learn about the basic implementation model
- [FXCH Leveraged Model](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Models/FXCH-Leveraged-Model) - Explore the advanced implementation model