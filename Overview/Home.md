# REDIS Mirror - Documentation

Welcome to the REDIS Mirror, the open standard for Off-Exchange and credit-based communication. This wiki provides comprehensive technical documentation for the REDIS Mirror concept, focusing on workflow and integration.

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

## Documentation Sections

### Overview
- Introduction - Comprehensive introduction to REDIS Mirror
- Core Concepts - Fundamental concepts of REDIS Mirror
- Business Benefits - Benefits for exchanges, WSPs, and Users

### Reference Model
- 1:1 "Off-Exchange" Model - OES Implementation with REDIS Mirror

### Integration Guide
- Architecture - System architecture overview
- Configuration - Redis setup requirements with stream-writeable replica
- Exchange - Integration guide for exchanges
- WSP - Integration guide for WSPs

### Workflow
- Integration Flows - Detailed flow diagrams
- Settlement - Settlement process documentation
- Error Handling - Error handling guide
- Scaling Considerations - Performance and scaling guidance

### Reference
- Data - Data structures used in REDIS Mirror
- API - API reference for REDIS Mirror
- Keys - Redis key standards and best practices

### Appendix
- Glossary - Definitions of terms used in the documentation
- FAQ - Answers to common questions
- Examples - Example scenarios illustrating REDIS Mirror in action

## Key Features of REDIS Mirror

REDIS Mirror focuses on these key features:

1. **Stream-Writeable Replica**: A special Redis replica configuration that allows Exchanges to read and write to streams + read Credit Inventory "CI" key values
2. **ACL Security**: Advanced Access Control Lists that restrict Exchange access to specific operations
3. **1:1 Pledge Model**: Assets pledged from WSP get mirrored at the Exchange
4. **Architecture**: Streamlined deployment with WSP Redis and stream-writeable replica

```mermaid
flowchart LR
    WSP_REDIS[WSP Redis] -->|"Replicate"| REPLICA[Stream-Writeable Replica]
    
    WSP[WSP Components] -->|"Read/Write"| WSP_REDIS
    WSP -->|"Subscribe"| REPLICA
    
    EXCHANGE[Exchange Components] -->|"Write to Streams\nRead CI Values"| REPLICA
```

## Getting Started

If you're new to REDIS Mirror, we recommend starting with the Introduction to understand the basic concepts and benefits. Then, explore the 1:1 Off-Exchange Model to understand the implementation approach.

For technical teams looking to implement REDIS Mirror, the Integration Guide provides detailed information on system architecture, Redis configuration with stream-writeable replica, and integration steps for both exchanges and WSPs.

The Redis Configuration document contains detailed instructions for setting up the stream-writeable replica with the correct ACL configuration.

## About This Documentation

This documentation is designed to be a comprehensive guide to REDIS Mirror, including:

- Conceptual overviews
- Implementation model
- Integration guidance
- Workflow documentation
- Technical reference
- Examples and FAQs

All diagrams are created using Mermaid notation, which is supported by GitHub wikis.