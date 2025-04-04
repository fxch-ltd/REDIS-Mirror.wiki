# Redis Mirror Community Edition System Architecture

This document provides a comprehensive overview of the Redis Mirror Community Edition system architecture, detailing how the various components interact to enable off-exchange integration between exchanges and custodians.

## High-Level Architecture

Redis Mirror Community Edition implements a streamlined architecture that enables real-time synchronization of asset balances and credit information between Wallet Service Providers (WSPs) and exchanges.

```mermaid
flowchart TD
    subgraph "WSP Environment"
        WSP_UI[WSP User Interface]
        VAULT[Pledge Vault]
        WSP_ADAPTER[WSP Redis Adapter]
        WSP_REDIS[WSP Redis]
    end
    
    subgraph "Exchange Environment"
        EX_ADAPTER[Exchange Redis Adapter]
        REPLICA[Stream-Writeable Replica]
        ACCOUNT_SYS[Account System]
        TRADING_SYS[Trading System]
        SETTLEMENT_SYS[Settlement System]
    end
    
    WSP_UI -->|"Pledge/Unpledge Requests"| VAULT
    VAULT -->|"Vault Status Updates"| WSP_ADAPTER
    WSP_ADAPTER -->|"Publish Events"| WSP_REDIS
    
    WSP_REDIS -->|"Replicate"| REPLICA
    
    WSP_ADAPTER -->|"Subscribe to Events"| REPLICA
    EX_ADAPTER -->|"Write to Streams"| REPLICA
    EX_ADAPTER -->|"Credit Updates"| ACCOUNT_SYS
    ACCOUNT_SYS -->|"Balance Updates"| TRADING_SYS
    TRADING_SYS -->|"Trading Activity"| SETTLEMENT_SYS
    SETTLEMENT_SYS -->|"Settlement Status"| EX_ADAPTER
```

*Figure 1: High-level Redis Mirror Community Edition architecture*

## Component Architecture

### WSP Components

```mermaid
flowchart LR
    subgraph "WSP Components"
        WSP_UI[User Interface]
        VAULT_MGR[Vault Manager]
        PLEDGE_SVC[Pledge Service]
        REDIS_ADAPTER[Redis Adapter]
        SETTLEMENT_SVC[Settlement Service]
    end
    
    WSP_UI -->|"User Actions"| PLEDGE_SVC
    PLEDGE_SVC -->|"Vault Operations"| VAULT_MGR
    PLEDGE_SVC -->|"Pledge Events"| REDIS_ADAPTER
    REDIS_ADAPTER -->|"Exchange Responses"| PLEDGE_SVC
    SETTLEMENT_SVC -->|"Settlement Operations"| VAULT_MGR
    SETTLEMENT_SVC -->|"Settlement Events"| REDIS_ADAPTER
```

*Figure 2: WSP component architecture*

#### Key WSP Components:

1. **User Interface**: Provides the interface for users to pledge and unpledge assets
2. **Vault Manager**: Manages the secure storage of assets in dedicated pledge vaults
3. **Pledge Service**: Processes pledge and unpledge requests
4. **Redis Adapter**: Handles communication with the Redis layer
5. **Settlement Service**: Manages the settlement process at End-of-Day

### Exchange Components

```mermaid
flowchart LR
    subgraph "Exchange Components"
        REDIS_ADAPTER[Redis Adapter]
        CREDIT_MGR[Credit Manager]
        ACCOUNT_SVC[Account Service]
        TRADING_SVC[Trading Service]
        SETTLEMENT_SVC[Settlement Service]
        RECONCILIATION[Reconciliation Engine]
    end
    
    REDIS_ADAPTER -->|"Pledge Events"| CREDIT_MGR
    CREDIT_MGR -->|"Credit Updates"| ACCOUNT_SVC
    ACCOUNT_SVC -->|"Balance Updates"| TRADING_SVC
    TRADING_SVC -->|"Trading Activity"| SETTLEMENT_SVC
    SETTLEMENT_SVC -->|"Settlement Data"| RECONCILIATION
    RECONCILIATION -->|"Reconciliation Results"| SETTLEMENT_SVC
    SETTLEMENT_SVC -->|"Settlement Status"| REDIS_ADAPTER
```

*Figure 3: Exchange component architecture*

#### Key Exchange Components:

1. **Redis Adapter**: Handles communication with the Redis layer
2. **Credit Manager**: Manages credit inventory and credit limits
3. **Account Service**: Updates user account balances based on credit changes
4. **Trading Service**: Enables trading with credited assets
5. **Settlement Service**: Manages the settlement process at End-of-Day
6. **Reconciliation Engine**: Verifies that [assets - credits] ≥ 0 for settlement

### Redis Layer Components

```mermaid
flowchart LR
    WSP_REDIS[WSP Redis] -->|"Replication"| REPLICA[Stream-Writeable Replica]
    
    WSP[WSP Components] -->|"Read/Write"| WSP_REDIS
    WSP -->|"Subscribe"| REPLICA
    
    EXCHANGE[Exchange Components] -->|"Write to Streams Only"| REPLICA
```

*Figure 4: Redis layer architecture with stream-writeable replica*

#### Key Redis Components:

1. **WSP Redis**: Primary Redis instance at the WSP for write operations
2. **Stream-Writeable Replica**: Special replica that allows the Exchange to write to stream keys via ACL rules

## Data Flow Architecture

### Pledge Process Data Flow

```mermaid
sequenceDiagram
    participant User
    participant WSP_UI as WSP UI
    participant Vault as Vault Manager
    participant WSP_Adapter as WSP Redis Adapter
    participant WSP_Redis as WSP Redis
    participant Replica as Stream-Writeable Replica
    participant EX_Adapter as Exchange Redis Adapter
    participant Credit as Credit Manager
    participant Account as Account Service
    
    User->>WSP_UI: Request pledge of assets
    WSP_UI->>Vault: Lock assets in vault
    Vault-->>WSP_UI: Confirm assets locked
    WSP_UI->>WSP_Adapter: Request pledge publication
    WSP_Adapter->>WSP_Redis: Publish pledge request
    WSP_Redis->>Replica: Replicate (including pledge request)
    WSP_Adapter->>Replica: Subscribe to Exchange responses
    
    EX_Adapter->>Replica: Poll/Subscribe for new requests
    EX_Adapter->>Credit: Process credit request
    Credit->>Account: Update user account
    Account-->>Credit: Confirm account updated
    Credit-->>EX_Adapter: Confirm credit processed
    EX_Adapter->>Replica: Write ack/nack to stream
    
    WSP_Adapter->>WSP_UI: Relay ack/nack from stream
    WSP_UI->>User: Confirm pledge status
```

*Figure 5: Pledge process data flow with stream-writeable replica*

### Trading Process Data Flow

```mermaid
sequenceDiagram
    participant User
    participant Trading as Trading UI
    participant Account as Account Service
    participant Credit as Credit Manager
    
    User->>Trading: Submit trade order
    Trading->>Account: Check available balance
    Account->>Credit: Verify against credit inventory
    Credit-->>Account: Confirm available credit
    Account-->>Trading: Confirm available balance
    Trading->>Trading: Execute trade
    Trading->>Account: Update balances
    Account->>Credit: Update credit utilization
```

*Figure 6: Trading process data flow*

### Settlement Process Data Flow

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

*Figure 7: Settlement process data flow with stream-writeable replica*

## Security Architecture

Redis Mirror Community Edition implements a comprehensive security architecture to protect assets and ensure the integrity of the system.

### Network Security

```mermaid
flowchart TD
    subgraph "WSP Network"
        WSP_COMP[WSP Components]
        WSP_REDIS[WSP Redis]
        WSP_FW[Firewall]
    end
    
    subgraph "Exchange Network"
        EX_COMP[Exchange Components]
        REPLICA[Stream-Writeable Replica]
        EX_FW[Firewall]
    end
    
    WSP_COMP -->|"TLS"| WSP_REDIS
    WSP_REDIS -->|"TLS"| WSP_FW
    WSP_FW -->|"TLS"| EX_FW
    EX_FW -->|"TLS"| REPLICA
    EX_COMP -->|"TLS"| REPLICA
```

*Figure 8: Network security architecture*

### Authentication and Authorization

```mermaid
flowchart LR
    WSP[WSP Adapter] -->|"Auth Request"| AUTH[Redis AUTH]
    EX[Exchange Adapter] -->|"Auth Request"| AUTH
    
    AUTH -->|"ACL Check"| ACL[Redis ACL]
    ACL -->|"Allow/Deny"| REDIS[Redis Commands]
    
    subgraph "ACL Rules"
        WSP_RULE[WSP: Full Access]
        EX_RULE[Exchange: Stream Write Only]
    end
    
    ACL -->|"Apply"| WSP_RULE
    ACL -->|"Apply"| EX_RULE
```

*Figure 9: Authentication and authorization flow with ACL rules*

### Vault Security

```mermaid
flowchart TD
    subgraph "Lobster Basket Policy"
        USER -->|"Cannot Remove Without Permission"| ASSETS
        EXCHANGE -->|"Can Call Unconditionally"| ASSETS
    end
    
    ASSETS -->|"Secured In"| VAULT[Cold Storage Vault]
    VAULT -->|"Protected By"| MPC[Multi-Party Computation]
    VAULT -->|"Protected By"| HSM[Hardware Security Modules]
```

*Figure 10: Vault security architecture*

## Redundancy and Reliability

Redis Mirror Community Edition includes basic redundancy and reliability features.

### Basic Redundancy

```mermaid
flowchart LR
    WSP_REDIS[WSP Redis] -->|"Replication"| REPLICA[Stream-Writeable Replica]
    
    WSP_REDIS -->|"Persistence"| WSP_DISK[Disk Storage]
    REPLICA -->|"Persistence"| REPLICA_DISK[Disk Storage]
    
    WSP_REDIS -->|"Backup"| BACKUP[Backup Storage]
```

*Figure 11: Basic redundancy architecture*

### Fault Tolerance Mechanisms

```mermaid
flowchart LR
    subgraph "Fault Tolerance"
        RETRY[Retry Mechanism]
        CIRCUIT[Circuit Breaker]
        IDEMPOTENT[Idempotent Operations]
    end
    
    ERROR -->|"Triggers"| RETRY
    RETRY -->|"If Persistent"| CIRCUIT
    CIRCUIT -->|"When Open"| IDEMPOTENT
```

*Figure 12: Fault tolerance mechanisms*

## Deployment Architecture

Redis Mirror Community Edition uses a simplified deployment architecture.

### Basic Deployment

```mermaid
flowchart TD
    subgraph "WSP Infrastructure"
        WSP_APP[WSP Application]
        WSP_DB[WSP Database]
        WSP_REDIS[WSP Redis]
    end
    
    subgraph "Exchange Infrastructure"
        EX_APP[Exchange Application]
        EX_DB[Exchange Database]
        REPLICA[Stream-Writeable Replica]
    end
    
    WSP_APP <-->|"Data Access"| WSP_DB
    WSP_APP <-->|"Redis Protocol"| WSP_REDIS
    
    WSP_REDIS -->|"Replication"| REPLICA
    
    EX_APP <-->|"Redis Protocol"| REPLICA
    EX_APP <-->|"Data Access"| EX_DB
```

*Figure 13: Basic deployment architecture*

## Integration Points

Redis Mirror Community Edition provides several key integration points for exchanges and WSPs.

### WSP Integration Points

```mermaid
flowchart LR
    subgraph "WSP System"
        VAULT[Vault System]
        USER_MGMT[User Management]
        ASSET_MGMT[Asset Management]
        SETTLEMENT[Settlement System]
    end
    
    subgraph "Redis Mirror Integration"
        REDIS_ADAPTER[Redis Adapter]
    end
    
    VAULT <-->|"Vault Operations"| REDIS_ADAPTER
    USER_MGMT <-->|"User Permissions"| REDIS_ADAPTER
    ASSET_MGMT <-->|"Asset Movements"| REDIS_ADAPTER
    SETTLEMENT <-->|"Settlement Process"| REDIS_ADAPTER
```

*Figure 14: WSP integration points*

### Exchange Integration Points

```mermaid
flowchart LR
    subgraph "Exchange System"
        ACCOUNT[Account System]
        TRADING[Trading System]
        RISK[Risk Management]
        SETTLEMENT[Settlement System]
    end
    
    subgraph "Redis Mirror Integration"
        REDIS_ADAPTER[Redis Adapter]
    end
    
    ACCOUNT <-->|"Credit Operations"| REDIS_ADAPTER
    TRADING <-->|"Trading Limits"| REDIS_ADAPTER
    RISK <-->|"Risk Parameters"| REDIS_ADAPTER
    SETTLEMENT <-->|"Settlement Process"| REDIS_ADAPTER
```

*Figure 15: Exchange integration points*

## Performance Architecture

Redis Mirror Community Edition is designed to handle high throughput and low latency requirements.

### Performance Optimization

```mermaid
flowchart TD
    subgraph "Performance Optimizations"
        CONN_POOL[Connection Pooling]
        PIPELINING[Redis Pipelining]
        BATCHING[Batch Processing]
        CACHING[Local Caching]
    end
    
    REQUEST -->|"Processed By"| CONN_POOL
    CONN_POOL -->|"Uses"| PIPELINING
    PIPELINING -->|"Implements"| BATCHING
    RESPONSE -->|"Stored In"| CACHING
```

*Figure 16: Performance optimization architecture*

## Monitoring and Observability

Redis Mirror Community Edition includes basic monitoring and observability capabilities.

### Monitoring Architecture

```mermaid
flowchart TD
    subgraph "Redis Mirror Components"
        WSP[WSP Components]
        WSP_REDIS[WSP Redis]
        REPLICA[Stream-Writeable Replica]
        EXCHANGE[Exchange Components]
    end
    
    subgraph "Monitoring Stack"
        METRICS[Metrics Collection]
        LOGS[Log Aggregation]
        ALERTS[Alerting System]
        DASHBOARD[Monitoring Dashboard]
    end
    
    WSP -->|"Metrics"| METRICS
    WSP_REDIS -->|"Metrics"| METRICS
    REPLICA -->|"Metrics"| METRICS
    EXCHANGE -->|"Metrics"| METRICS
    
    WSP -->|"Logs"| LOGS
    WSP_REDIS -->|"Logs"| LOGS
    REPLICA -->|"Logs"| LOGS
    EXCHANGE -->|"Logs"| LOGS
    
    METRICS -->|"Thresholds"| ALERTS
    LOGS -->|"Patterns"| ALERTS
    
    METRICS -->|"Visualize"| DASHBOARD
    LOGS -->|"Visualize"| DASHBOARD
    ALERTS -->|"Visualize"| DASHBOARD
```

*Figure 17: Monitoring and observability architecture*

## Stream-Writeable Replica Architecture

The key architectural feature of Redis Mirror Community Edition is the stream-writeable replica configuration.

```mermaid
flowchart TD
    subgraph "WSP Environment"
        WSP[WSP Application]
        WSP_REDIS[WSP Redis]
    end
    
    subgraph "Exchange Environment"
        EXCHANGE[Exchange Application]
        REPLICA[Stream-Writeable Replica]
    end
    
    WSP -->|"Read/Write All Keys"| WSP_REDIS
    WSP_REDIS -->|"Replicate"| REPLICA
    EXCHANGE -->|"Write to Streams Only\nvia Special ACL"| REPLICA
    WSP -->|"Subscribe to Stream Events"| REPLICA
    
    subgraph "ACL Configuration"
        ACL[Access Control List]
        WSP_USER[WSP User: Full Access]
        EX_USER[Exchange User:\nStream Write Only]
    end
    
    REPLICA -->|"Enforced By"| ACL
    ACL -->|"Defines"| WSP_USER
    ACL -->|"Defines"| EX_USER
```

*Figure 18: Stream-writeable replica architecture with ACL configuration*

## Summary

The Redis Mirror Community Edition architecture provides a streamlined, secure, and efficient foundation for implementing off-exchange integration between exchanges and custodians. The architecture leverages Redis as a communication layer, with clear separation of responsibilities between WSPs and exchanges.

Key architectural characteristics include:
- Simplified design with WSP Redis and stream-writeable replica
- Special ACL configuration allowing Exchange to write only to streams
- Real-time synchronization of asset balances and credit information
- Secure communication and storage of assets
- Clear integration points for WSPs and exchanges
- Basic monitoring and observability

This architecture enables the implementation of the 1:1 Off-Exchange model, providing a straightforward approach for organizations looking to implement Redis Mirror.

---

**Next:**
- [Redis Configuration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Redis-Configuration) - Learn about Redis setup requirements
- [Exchange Integration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Exchange-Integration) - Step-by-step integration guide for exchanges
- [WSP Integration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-WSP-Integration) - Step-by-step integration guide for WSPs