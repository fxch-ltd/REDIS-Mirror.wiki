# REDIS Mirror System Architecture

> _This page is the canonical reference for REDIS Mirror system architecture. Other pages may summarize concepts without repeating these diagrams._

This document outlines the system-wide architecture of the REDIS Mirror model, including the roles of each participant, Redis key namespace, and stream coordination mechanisms.

---

## Components

**User**  
- Initiates pledges and trades directly or Exchange UI/API  
- Monitors mirrored credit balances on the Exchange  
- Withdraws or re-pledges assets at will  

**Wallet Service Provider (WSP)**  
- Maintains pledged funds in secure vaults for the benefit of Exchange  
- Issues `Credit Request` messages when User pledges/un-pledges  
- Maintains and updates the CI keys  

**Exchange**  
- Adjudicate on `Credit Request` messages  
- Maintains its own internal credit records  
- Initiates settlement upon trade execution  

---

## Redis Master-Replica set

- Serves as the central data layer and message bus  
- Hosts the CI keys and Redis streams used for real-time communication  
- Ensures data durability and ordering for auditability  

All keys and streams are namespaced by WSP and Exchange:

- CI keys: `ci:<custodian>:<user_id>:<exchange>`  
- Streams: `credit-request:<custodian>:<user_id>:<exchange>`  

This structure ensures multi-party compatibility and clean isolation.

---

## Data Flow Summary


1. User Pledges some assets to a designated Exchange via WSP UI or API
2. WSP locks funds and publishes a `Credit Request` on Redis Stream  
3. Exchange validates and accepts the request, credits funds  
3. WSP updates the CI key in Redis  
4. User starts trading using credited funds  
5. At EoD, Exchange sends settlement obligations report to User, then  
6. Exchange pulls SOLD lent assets from pledge vault via WSP API
8. WSP reduces CI keys to match settled asset movement  

---

## Deployment Notes

- Deploy Redis with AOF (Append-Only File) persistence and high availability  
- Configure stream TTLs based on regulatory or audit requirements  
- Apply strict ACL rules to isolate counterparties in the key namespace  

---

For detailed implementation, see:  
- [Pledge Process](pledge-process)  
- [Credit Inventory Management](credit-inventory-management)  
- [Settlement Process](settlement-process)  
- [Exchange Integration](exchange-integration)  