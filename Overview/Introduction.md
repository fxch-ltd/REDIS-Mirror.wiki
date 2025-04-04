# Introduction to Redis Mirror

## What is Redis Mirror?

Redis Mirror is a standardized approach for "off-Exchange" integration between cryptocurrency exchanges and custodians. It leverages Redis distributed cache technology to allow exchanges to "mirror" user asset balances held at Wallet Service Providers (WSPs) and custodians without requiring direct asset transfers.

This standard enables users to trade on exchanges using assets that remain securely held at their custodian of choice, addressing key challenges in the cryptocurrency trading ecosystem.

## The Problem

Leading Wallet Service Providers (WSPs) have developed bespoke "off-Exchange" custody solutions that require exchanges to implement custom integrations for each provider. This approach has created several significant challenges:

1. **Integration Complexity**: Each custodian or WSP requires a unique integration, creating a fragmented landscape
2. **Resource Intensive**: Significant development and maintenance overhead for exchanges
3. **Limited Scalability**: Difficulty adding new custodian relationships
4. **Operational Overhead**: Managing multiple integration points increases operational complexity
5. **Security Concerns**: Moving assets between custodians and exchanges introduces security risks

![Integration Complexity](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-assets/integration_complexity.png)
*Figure 1: The complexity of bespoke integrations between exchanges and custodians*

## The Solution

Redis Mirror addresses these challenges by providing a standardized integration layer between exchanges and custodians. The solution is:

1. **Standardized**: Common protocol for all custodian integrations
2. **Simple**: Significantly simpler than proprietary APIs
3. **Flexible**: Works for both basic and complex use cases
4. **Efficient**: Minimizes development and operational overhead
5. **Secure**: Maintains strong security and settlement guarantees

At its core, Redis Mirror operates on the concept of Credit Inventory (CI), which represents a temporary "loan" that an exchange provides to users while waiting for deferred settlement. This approach allows users to trade with assets that remain at their custodian.

```mermaid
flowchart LR
    WSP[Wallet Service Provider] -->|Publishes Pledge| REDIS[Redis Cache]
    REDIS -->|Notifies| EXCHANGE[Exchange]
    EXCHANGE -->|Credits Account| USER[User Account]
    EXCHANGE -->|Records| CI[Credit Inventory]
```

## Key Benefits

Redis Mirror provides significant benefits to all participants in the trading ecosystem:

### For Exchanges

- One standard integration that works with multiple custodians
- Reduced operational complexity
- Enhanced risk management
- Easy addition of new custodian relationships

### For Wallet Service Providers (WSPs)

- Standardized exchange connections
- Enhanced value proposition for clients
- Operational efficiency
- Improved security posture

### For End Users

- Trade without transferring assets to exchanges
- Reduced counterparty risk
- Streamlined experience
- Support for both simple collateral and leveraged trading

## Implementation Models

Redis Mirror supports two primary implementation models:

1. **1:1 Off-Exchange Model (Level 0)**:
   - Direct pledge relationship between user, WSP, and exchange
   - Assets pledged at WSP are mirrored 1:1 at the exchange
   - Settlement occurs between the WSP and exchange directly

2. **FXCH Leveraged Cross-Exchange Model**:
   - FXCH acts as an intermediary between users and exchanges
   - Supports portfolio margin calculations and leveraged positions
   - Enables unified account across multiple exchanges
   - Centralized settlement process managed by FXCH

These models are explored in detail in the [Implementation Models](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Models/Model-Comparison) section.

## How Redis Mirror Works

Redis Mirror uses Redis distributed cache technology to enable real-time synchronization of balance and pledge information between WSPs and exchanges. The process works as follows:

1. Users pledge assets through their WSP
2. The WSP locks these assets in a dedicated vault
3. Pledge details are passed to the exchange using Redis protocol
4. The exchange acknowledges the pledge and credits the user's account
5. The user can trade with these credited assets
6. At the end of the trading day, settlement occurs to reconcile all trading activity

This approach provides a secure, efficient way for users to trade with assets that remain at their custodian, reducing counterparty risk while maintaining trading flexibility.

## Next Steps

To learn more about Redis Mirror, explore the following sections:

- [Core Concepts](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Overview-Core-Concepts) - Understand the fundamental concepts behind Redis Mirror
- [Business Benefits](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Overview-Business-Benefits) - Explore the business advantages of the standard
- [Implementation Models](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Models/Model-Comparison) - Compare the different implementation approaches
- [Integration Guide](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Integration/Architecture) - Learn how to integrate with Redis Mirror

---

*Redis Mirror is an open standard developed by FXCH to simplify off-exchange credit-based trading solutions.*