# REDIS Mirror System Architecture

> _This page is the canonical reference for REDIS Mirror system architecture. Other pages may summarize concepts without repeating these diagrams._

This document outlines the system-wide architecture of the REDIS Mirror model, including the roles of each participant, REDIS key strategy, and stream coordination mechanisms.

---

## Components

**Wallet Service Provider (WSP)**  
- Maintains pledged funds in secure vaults  
- Issues `Credit Request` messages for pledging/un-pledging  
- Maintains and updates the CI Key

**Exchange**  
- Consumes `Credit Request` messages  
- Maintains its own internal credit record  
- Initiates settlement upon trade execution

**Redis**  
- Serves as the central data layer and message bus  
- Hosts the CI keys and Redis streams used for real-time communication  
- Ensures data durability and ordering for auditability

---

## Redis Namespace Strategy

All keys and streams are namespaced by WSP and Exchange:

- CI keys: `ci:<exchange>:<user_id>`
- Streams: `credit-request:<exchange>`, `settlement:<exchange>`

This structure ensures multi-party compatibility and clean isolation.

---

## Data Flow Summary

1. WSP locks funds and publishes a `Credit Request`  
2. Exchange validates and accepts the request  
3. WSP updates the CI key in Redis  
4. Exchange enables trading using its internal credit ledger  
5. Post-trade, Exchange sends a settlement request via Redis  
6. WSP confirms and processes the asset transfer  
7. WSP reduces the CI key to match asset movement

---

## Deployment Notes

- Redis should be deployed with AOF (Append-Only File) persistence and high availability  
- Streams should be configured with TTL based on regulatory or audit requirements  
- Namespacing should follow strict access control rules to isolate counterparties

---

For detailed implementation, see:
- [Pledge Process](pledge-process)
- [Credit Inventory Management](credit-inventory-management)
- [Settlement Process](settlement-process)
- [Exchange Integration](exchange-integration)

