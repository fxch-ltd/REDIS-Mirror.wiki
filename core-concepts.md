# Core Concepts

Core Concepts of REDIS Mirror: key players, credit tracking, and pledge lifecycle.

---

## 1 · Key Roles

**Wallet Service Provider (WSP)**  
- Custodies User's assets, locks pledged assets  
- Publishes credit requests; records CI keys on Exchange acceptance  

**Exchange**  
- Validates and processes credit requests  
- Updates internal records; triggers settlement post‑trade  

---

## 2 · Credit Inventory (CI)

Authoritative record of trading credit per user–exchange pair.  
- Redis key: `ci:<exchange>:<user>:<asset>`  
- Written by WSP; read by both parties  
- Updated by WSP after Exchange approval  

See [Credit Inventory Management](credit-inventory-management) for full workflow and key conventions.

---

## 3 · Pledge & Un‑Pledge Lifecycle

1. **Request**: WSP sends a credit request to the Exchange.  
2. **Review**: Exchange validates and accepts or rejects.  
3. **Update**: On acceptance, Exchange writes to CI; on rejection, no change.  
4. **Settlement**: Post‑trade, Exchange uses WSP's API to self‑settle pulling assets.  

Detailed flows in:  
- [Pledge Process](pledge-process)  
- [Credit Inventory Management](credit-inventory-management)  

---

*All message transport and performance tuning are covered under [Architecture](architecture) and [Performance](performance).*
