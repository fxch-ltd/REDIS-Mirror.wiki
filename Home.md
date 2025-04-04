# Redis Mirror Community Edition Documentation

Welcome to the Redis Mirror Community Edition documentation. This wiki provides comprehensive technical documentation for the Redis Mirror concept, focusing on workflow and integration rather than code-level details.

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
    EXCHANGE -->|Write to Streams Only| REPLICA
    WSP -->|Subscribe to| REPLICA
    
    subgraph "Redis Mirror CE"
        WSP_REDIS
        REPLICA
    end
```

## Documentation Sections

### Overview
- [Introduction](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Overview-Introduction) - Comprehensive introduction to Redis Mirror
- [Core Concepts](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Overview-Core-Concepts) - Fundamental concepts of Redis Mirror
- [Business Benefits](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Overview-Business-Benefits) - Benefits for exchanges, WSPs, and users

### Models
- [1:1 Off-Exchange Model](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Models-1-1-Off-Exchange-Model) - Implementation model for Redis Mirror

### Integration Guide
- [Architecture](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Architecture) - System architecture overview
- [Redis Configuration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Redis-Configuration) - Redis setup requirements with stream-writeable replica
- [Exchange Integration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Exchange-Integration) - Integration guide for exchanges
- [WSP Integration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-WSP-Integration) - Integration guide for WSPs

### Workflow Documentation
- [Integration Flows](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Integration-Flows) - Detailed flow diagrams
- [Settlement Process](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Settlement-Process) - Settlement process documentation
- [Error Handling](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Error-Handling) - Error handling guidance
- [Scaling Considerations](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Workflow-Scaling-Considerations) - Performance and scaling guidance

### Reference
- [Data Structures](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Reference-Data-Structures) - Data structures used in Redis Mirror
- [API Reference](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Reference-API-Reference) - API reference for Redis Mirror
- [Redis Keys](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Reference-Redis-Keys) - Redis key standards and best practices

### Appendix
- [Glossary](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Appendix-Glossary) - Definitions of terms used in the documentation
- [FAQ](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Appendix-FAQ) - Answers to common questions
- [Example Scenarios](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Appendix-Example-Scenarios) - Example scenarios illustrating Redis Mirror in action

## Key Features of Redis Mirror

Redis Mirror focuses on these key features:

1. **Stream-Writeable Replica**: A special Redis replica configuration that allows the Exchange to write only to stream keys
2. **ACL Security**: Advanced Access Control Lists that restrict Exchange access to specific operations
3. **1:1 Pledge Model**: Assets pledged at WSP are mirrored at the exchange
4. **Simplified Architecture**: Streamlined deployment with WSP Redis and stream-writeable replica

```mermaid
flowchart LR
    WSP_REDIS[WSP Redis] -->|"Replicate"| REPLICA[Stream-Writeable Replica]
    
    WSP[WSP Components] -->|"Read/Write"| WSP_REDIS
    WSP -->|"Subscribe"| REPLICA
    
    EXCHANGE[Exchange Components] -->|"Write to Streams Only"| REPLICA
```

## Getting Started

If you're new to Redis Mirror, we recommend starting with the [Introduction](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Overview-Introduction) to understand the basic concepts and benefits. Then, explore the [1:1 Off-Exchange Model](https:-/github.com/fxch-ltd/REDIS-Mirror/wiki/Models-1-1-Off-Exchange-Model) to understand the implementation approach.

For technical teams looking to implement Redis Mirror, the [Integration Guide](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Architecture) provides detailed information on system architecture, Redis configuration with stream-writeable replica, and integration steps for both exchanges and WSPs.

The [Redis Configuration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Redis-Configuration) document contains detailed instructions for setting up the stream-writeable replica with the correct ACL configuration.

## About This Documentation

This documentation is designed to be a comprehensive guide to Redis Mirror, including:

- Conceptual overviews
- Implementation model
- Integration guidance
- Workflow documentation
- Technical reference
- Examples and FAQs

All diagrams are created using Mermaid notation, which is supported by GitHub wikis.