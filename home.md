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

## Business Benefits

- Single‑standard integration: one Redis Mirror protocol replaces multiple bespoke APIs, cutting development effort by ~75%.  
- Familiar technology stack: leverages existing Redis skills and tooling, minimizing ramp‑up and maintenance costs.  
- Many‑to‑many scalability: support any number of Exchanges and WSPs with a single implementation.  
- Consistent settlement & security: standardized process and ACL‑driven policies ensure reliability and compliance.  
- Faster time‑to‑market: onboard new partners in weeks instead of months.

## Key Technical Features

1. **Stream-Writeable Replica**: A special Redis replica configuration that allows Exchanges to:
   - Write to stream keys for event-based communication
   - Read Credit Inventory (CI) key values
   - Operate within their own network environment

2. **ACL Security**: Advanced Access Control Lists that restrict Exchange access to specific operations:
```redis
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
