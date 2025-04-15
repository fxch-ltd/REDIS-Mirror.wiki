# REDIS Mirror

REDIS Mirror is a standardized protocol for "off-Exchange" integration between cryptocurrency Exchanges and Wallet Service Providers (WSPs)/custodians. It leverages Redis distributed cache technology to enable Exchanges to "mirror" User asset balances held at WSPs without requiring direct asset transfers.

## Technical Architecture

```mermaid
flowchart TD
    subgraph "WSP Environment"
        WSP[Wallet Service Provider]
        WSP_REDIS[WSP Redis]
    end
    
    subgraph "Exchange Environment"
        EXCHANGE[Exchange]
        REPLICA[Stream-Writeable Replica]
    end
    
    USER[User] -->|Pledge Request| WSP
    USER -->|Trade| EXCHANGE
    
    WSP -->|Read/Write| WSP_REDIS
    WSP_REDIS -->|Replicate| REPLICA
    EXCHANGE -->|Write to Streams| REPLICA
    EXCHANGE -->|Read CI Values| REPLICA
    WSP -->|Subscribe to| REPLICA
    
    subgraph "REDIS Mirror CE"
        WSP_REDIS
        REPLICA
    end
```

## The Problem & Solution

Leading WSPs have developed bespoke "off-Exchange" custody solutions that require Exchanges to implement custom integrations for each provider. This creates integration complexity, resource overhead, limited scalability, and security concerns.

REDIS Mirror addresses these challenges by providing a standardized integration layer using Redis as the communication mechanism. This enables:

- A common protocol for all custodian integrations
- Simplified implementation compared to proprietary APIs
- Reduced development and operational overhead
- Strong security and settlement guarantees

## Key Technical Features

1. **Stream-Writeable Replica**: A special Redis replica configuration that allows Exchanges to:
   - Write to stream keys for event-based communication
   - Read Credit Inventory (CI) key values
   - Operate within their own network environment

2. **ACL Security**: Advanced Access Control Lists that restrict Exchange access to specific operations:
   ```
   user exchange on ><exchange-password> ~* -@all +xadd +get +auth +ping +info
   ```

3. **1:1 Pledge Model**: Assets pledged at WSP are mirrored 1:1 at the Exchange with:
   - Double-entry accounting for Credit Inventory
   - Secure "lobster basket" vault policies
   - End-of-day settlement process

4. **Standardized Key Structure**: Consistent Redis key naming conventions

## How It Works

REDIS Mirror uses Redis distributed cache technology to enable real-time synchronization between WSPs and Exchanges:

```mermaid
flowchart LR
    WSP_REDIS[WSP Redis] -->|"Replicate"| REPLICA[Stream-Writeable Replica]
    
    WSP[WSP Components] -->|"Read/Write"| WSP_REDIS
    WSP -->|"Subscribe"| REPLICA
    
    EXCHANGE[Exchange Components] -->|"Write to Streams\nRead CI Values"| REPLICA
```

The process flow:

1. Users pledge assets through their WSP application
2. The WSP locks these assets under dedicated policies
3. Pledge details are passed to the Exchange as a Credit Request using Redis stream
4. Exchange acknowledges the pledge and credits the User's account
5. WSP updates the relevant Credit Inventory Redis Keys
6. User can trade with credited assets
7. At agreed End-of-day, settlement occurs to reconcile all trading activity

## Documentation Structure

This wiki provides comprehensive technical documentation for REDIS Mirror:

### Core Concepts
- [Core Concepts](Core-Concepts) - Fundamental technical concepts
- [1:1 Off-Exchange Model](1-1-Off-Exchange-Model) - Implementation model details
- [Business Benefits](Business-Benefits) - Value proposition for participants

### Implementation Guide
- [Architecture](../Implementation%20Guide/Architecture) - System architecture overview
- [Redis Configuration](../Implementation%20Guide/Redis-Configuration) - Redis setup requirements
- [Exchange Integration](../Implementation%20Guide/Exchange-Integration) - Integration guide for Exchanges
- [WSP Integration](../Implementation%20Guide/WSP-Integration) - Integration guide for WSPs

### Operational Workflows
- [Pledge Process](../Operational%20Workflows/Pledge-Process) - Detailed pledge workflow
- [Credit Inventory Management](../Operational%20Workflows/Credit-Inventory-Management) - CI management
- [Settlement Process](../Operational%20Workflows/Settlement-Process) - Settlement workflow

### Technical Reference
- [API Reference](../Technical%20Reference/API-Reference) - API documentation
- [Redis Key Standards](../Technical%20Reference/Redis-Keys) - Key naming conventions
- [Data Structures](../Technical%20Reference/Data-Structures) - Data structure specifications

---

*REDIS Mirror is an open standard for off-exchange credit-based trading solutions.*
