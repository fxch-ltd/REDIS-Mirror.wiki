# Business Benefits of REDIS Mirror

REDIS Mirror provides significant business benefits to all participants in the cryptocurrency trading ecosystem. This document outlines these benefits for each stakeholder group and compares REDIS Mirror to existing solutions.


### 1. Competitive Advantage

- Imperative to offer Users asset protection capabilities
- Attract new TradFi safety-conscious clients
- Easier to convince Exchanges to integrate with a re-usable standard
- Close the gap with established competitors

### 2. Integration

- Standardised Exchange connections
- Familiar Redis tech stack to all Exchanges
- Lower development and maintenance costs
- Faster time-to-market for new Exchange relationships
- Redis has 16 years of existence

```mermaid
flowchart LR
    subgraph Before
        E1[Exchange] -->|Custom API 1| C1[Custodian 1]
        E1 -->|Custom API 2| C2[Custodian 2]
        E1 -->|Custom API 3| C3[Custodian 3]
    end
    
    subgraph After
        E2[Exchange] -->|Redis Mirror| RM[Redis]
        RM -->|Standard Protocol| C4[Custodian 1]
        RM -->|Standard Protocol| C5[Custodian 2]
        RM -->|Standard Protocol| C6[Custodian 3]
    end
```

*Figure 1: Integration landscape before and after Redis Mirror*

### 3. Operational Simplicity

- Simplified settlement processes with no User dependency
- Standardised workflow and legal setup
- Unified and scalable monitoring and alerting (e.g. multiple Custodian to multiple Exchanges)


## Comparison with proprietary solutions


| Aspect | Proprietary Solutions | REDIS Mirror |
|--------|----------------------|--------------|
| **Integration Effort** | High (custom per provider) | Low (one standard) |
| **Maintenance** | Complex (multiple APIs) | Simple (one protocol) |
| **Scalability** | Limited (1:1 relationships) | High (many-to-many) |
| **Features** | Varies by provider | Consistent |
| **Settlement** | Provider-specific | Standardised process |
| **Security Model** | Varies by implementation | Consistent, policy-based |
| **Cost** | Higher (multiple bespoke) | Lower (single standard) |


## Business Case Examples

### Case Study 1: Tier-1 Exchange

A Tier-1 Exchange with limited engineering resources wants to offer more institutional trading services:

- **Proprietary solutions**: Needs 6-12 months per custodian integration
- **REDIS Mirror**: One 2-month integration supports multiple WSP/custodians
~ 75% reduction in time-to-market, 60% cost savings

### Case Study 2: Custodian Expanding Services

A custodian looking to expand service offerings to trading clients:

- **Proprietary solution**: Hard sell to get 1-2 Exchanges to consider integration
- **REDIS Mirror**: Easier sell, reusable effort for Exchange
- **Result**: 1 = 5+ and growing


## Summary

Redis Mirror delivers substantial business benefits across the trading ecosystem:

- **For Exchanges**: Simplified integration, reduced complexity, reusability
- **For WSPs**: Easier to convince Exchanges, operationally efficient, competition gap fill
- **For End Users**: Required fund security, trading choices, streamlined experience

By standardizing off-exchange integration, REDIS Mirror creates a more efficient, secure, and flexible trading environment that benefits all participants.

---

**Next:**
- Implementation Models - Compare different implementation approaches
- Integration Guide - Learn how to integrate with Redis Mirror