# REDIS Mirror System Architecture

> _This page is the canonical reference for REDIS Mirror system architecture. Other pages may summarize concepts without repeating these diagrams._

This document outlines the system-wide architecture of the REDIS Mirror model, including participant roles, Redis key namespace, master‑replica deployment, and data flow.

---

## Components

**User**  
- Initiates pledges and trades directly via WSP or Exchange UI/API  
- Monitors mirrored credit balances on the Exchange  
- Withdraws or re‑pledges assets at will  

**Wallet Service Provider (WSP)**  
- Maintains pledged funds in secure vaults for the benefit of Exchange  
- Issues `Credit Request` messages when User pledges/un-pledges  
- Maintains and updates the CI keys  

**Exchange**  
- Adjudicates on `Credit Request` messages  
- Maintains its own internal credit records  
- Initiates settlement upon trade execution  

---

## Redis Master‑Replica Set

- **Master** node in the WSP region, with a **single Replica** in the Exchange's AWS region for low‑latency reads and failover  
- Central data layer and message bus hosting CI keys and Redis streams  
- Guarantees durability, ordering, and cross‑region resilience  

All keys and streams are namespaced by custodian and exchange:

- CI keys: `ci:<custodian>:<user_id>:<exchange>`  
- Streams: `credit-request:<custodian>:<user_id>:<exchange>`  

---

## Data Flow Summary

1. User pledges assets via WSP UI/API  
2. WSP locks funds and publishes a `Credit Request` on Redis stream  
3. Exchange validates and accepts, credits internal ledger  
4. WSP updates the CI key in Redis  
5. User begins trading using credited funds  
6. At EoD, Exchange sends settlement obligations report  
7. Exchange pulls settled assets from WSP via API  
8. WSP reduces CI keys to match asset movement  

---

_For detailed implementation, see:_  
- [Pledge Process](pledge-process)  
- [Credit Inventory Management](credit-inventory-management)  
- [Settlement Process](settlement-process)  
- [Exchange Integration](exchange-integration)
