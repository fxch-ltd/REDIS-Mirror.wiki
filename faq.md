# Frequently Asked Questions (FAQ)

This section addresses common questions from developers and integrators working with REDIS Mirror.

---

## Model-Specific Questions

**Q: What is the "1:1 Off-Exchange Model"?**  
It is a mechanism where users retain custody of assets while trading on a centralized exchange. Credit is granted off-chain and reconciled via REDIS.

**Q: Why use REDIS instead of a traditional message queue?**  
REDIS provides low-latency, high-throughput, and persistent messaging with native key/value storage. It’s ideal for high-frequency trading environments.

**Q: What types of financial instruments can be supported?**  
Any instrument traded on a centralized exchange: spot, perpetuals, futures, options. The model is agnostic to the product class.

**Q: How is credit granted and controlled in a 1:1 Off-Exchange Model?**

The Exchange evaluates any WSP credit request. WSP keeps record of credit granted with CI Keys. All communication and recording use REDIS-based messaging and keys.

For full technical details and workflow diagrams, see the [Credit Inventory Management](credit-inventory-management) page.

---

## Operational Questions

**Q: What happens during settlement?**  
Settlement is initiated by the exchange and verified by the WSP. Assets are moved only after on-chain instructions are validated. See the [Settlement Process](settlement-process) page.

**Q: What if the WSP and Exchange disagree on credit?**  
CI reconciliation will detect mismatches. Discrepancies can be resolved via automated or manual review, depending on your integration strategy.

**Q: What about un-pledging funds?**  
Un-pledging follows a mirrored process to pledging. The WSP requests an un-pledge; the Exchange accepts or rejects. If accepted, the WSP updates the CI Key and unlocks the asset.

---

## Implementation Questions

**Q: What are the minimum REDIS requirements?**  
You should run a high-availability Redis cluster with persistence enabled. Streams and keys must support atomic operations and TTL.

**Q: What libraries do you recommend?**  
- Python: `redis-py`, `aioredis`
- Node.js: `ioredis`
- Java: `lettuce`, `redisson`

**Q: Can the same Redis instance be shared by multiple Exchanges or WSPs?**  
Yes, with namespacing and strict access controls. For example, use `wsp1:exchangeA:ci:alice` to segregate CI keys per relationship.

**Q: How can I test REDIS Mirror before going live?**  
Use the reference Docker deployment and simulate pledge/unpledge flows. See the [Architecture](architecture) page for details.

---

## Security Questions

**Q: Is REDIS secure for financial messaging?**  
Yes, if configured properly:
- Use ACLs to limit key and stream access
- Isolate Redis on a VPN or private network
- Enable TLS and disable external access
- Avoid long-lived access tokens

---

For deeper implementation details, refer to the [Architecture](architecture), [Redis Configuration](redis-configuration), and [Exchange Integration](exchange-integration) pages.

