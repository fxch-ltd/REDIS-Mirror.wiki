# Introduction to REDIS Mirror

## What is REDIS Mirror?

REDIS Mirror is a standardized approach for "off-Exchange" integration between cryptocurrency exchanges and custodians. It leverages Redis distributed cache technology to allow exchanges to "mirror" user asset balances held at Wallet Service Providers (WSPs) and custodians without requiring direct asset transfers.

This standard enables users to trade on Exchanges using assets that remain securely held at their custodian of choice, addressing key challenges in the cryptocurrency trading ecosystem.

## The Problem

Leading Wallet Service Providers (WSPs) have developed bespoke "off-Exchange" custody solutions that require Exchanges to implement custom integrations for each provider. This approach has created several significant challenges:

1. **Integration Complexity**: Each custodian or WSP requires a unique integration, creating a fragmented landscape
2. **Resource Intensive**: Significant development and maintenance overhead for exchanges
3. **Limited Scalability**: Difficulty adding new custodian relationships
4. **Operational Overhead**: Managing multiple integration points increases operational complexity
5. **Security Concerns**: Moving assets between custodians and Exchanges introduces security risks


## The Solution

REDIS Mirror addresses these challenges by providing a standardized integration layer between Exchanges and custodians. The solution is:

1. **Standardized**: Common protocol for all custodian integrations
2. **Simple**: Significantly simpler than proprietary APIs
3. **Flexible**: Works for both basic and complex use cases
4. **Efficient**: Minimizes development and operational overhead
5. **Secure**: Maintains strong security and settlement guarantees

At its core, REDIS Mirror operates on the concept of Credit Inventory (CI), which represents a temporary "loan" that an exchange provides to users while waiting for deferred settlement. This approach allows users to trade with assets that remain at their custodian.

```mermaid
flowchart LR
    WSP[Wallet Service Provider] -->|Publishes Pledge| REDIS[Redis Cache]
    REDIS -->|Notifies| EXCHANGE[Exchange]
    EXCHANGE -->|Credits Account| USER[User Account]
    EXCHANGE -->|Records| CI[Credit Inventory]
```

## Key Benefits

REDIS Mirror provides significant benefits to all participants in the trading ecosystem:

### For Exchanges

- One standard integration that works with multiple custodians
- Reduced operational complexity
- Enhanced risk management
- Easy addition of new custodian relationships

### For Wallet Service Providers (WSPs)

- Easier to promote a re-usable interface to Exchanges
- Standardized connections
- Tick client non-custodial trading requirements
- Operational efficiency
- Closing gap with competitors

### For End Users

- Trade without transferring assets to exchanges
- Keep using your favourite WSP
- Streamlined experience with multiple Exchanges


## Implementation of 1:1Model

REDIS Mirror supports fully the Off-Exchange 1:1 model:

**1:1 Off-Exchange Model**:
   - Simple pledge relationship between User, WSP, and Exchange
   - Assets pledged at WSP are mirrored 1:1 at the exchange
   - Settlement occurs between the Exchange and WSP directly


## How REDIS Mirror Works

REDIS Mirror uses Redis distributed cache technology to enable real-time synchronization of balance and pledge information between WSPs and Exchanges. The process works as follows:

1. Users pledge assets through their WSP or Custodia application
2. The WSP locks these assets under dedicated policies
3. Pledge details are passed to the Exchange as a Credit Request using Redis stream
4. Exchange acknowledges the pledge and possibly approves and credits the User's account
5. WSP updates the relevant Credit Inventory Redis Keys
6. User can trade with credited assets, transfer or withdraw funds anytime
6. At agreed End-of-day, settlement occurs to reconcile all trading activity

This approach provides a secure, efficient way for users to trade with assets that remain at their custodian, reducing counterparty risk while maintaining trading flexibility.

## Next Steps

To learn more about REDIS Mirror, explore the following sections:

- Core Concepts - Understand the fundamental concepts behind Redis Mirror
- Business Benefits - Explore the business advantages of the standard
- Implementation Models - Compare the different implementation approaches
- Integration Guide - Learn how to integrate with Redis Mirror

---

*REDIS Mirror is an open standard developed by FXCH Ltd. to simplify off-exchange credit-based trading solutions.*