# Capacity Cheat‑Sheet

One‑pager with the hard limits & alert thresholds for a production **REDIS MIRROR** stack.  
Link from: *scaling‑considerations.md*, *monitoring‑observability.md*, and on‑call runbooks.

---

## Redis Node Limits (p95 ≤ 1 ms)

| Node Type | Safe Ops/s | Max Memory | Notes |
|-----------|-----------:|-----------:|-------|
| Primary (WSP) | ~250 k | 4 GB | AOF everysec, no Lua |
| Stream‑Writeable Replica | ~180 k | 4 GB | `replica-read-only no` |
| Read‑Only Replica | ~300 k | 4 GB | Latency < 0.8 ms |

*Scale‑out once ops/s exceed 70 % of safe value.*

---

## Stream Back‑Pressure

| Metric | Warn | Critical | Action |
|--------|-----:|---------:|--------|
| `stream.pending` | 500 | 1 000 | Auto‑scale consumers |
| Consumer lag | 5 s | 30 s | Add workers / split stream |
| `client-output-buffer` | 256 MB | 400 MB | Trim / move hot keys |

---

## CI Reconciliation Targets

* 50 k users per job (single‑thread), **≤ 10 s** runtime  
* Alert if a CI job > 15 s or mismatch count > 0  

---

## Alert Threshold Summary

| Category | Warn | Critical |
|----------|------|----------|
| Memory utilisation | 80 % | 90 % |
| Command latency p95 | 1 ms | 10 ms |
| Replication lag | 5 s | 30 s |
| ACL rejects | > 0 | > 10 / min |
| Stream length | 10 k | 100 k |

---

## Hot‑Key Checklist

* Hash‑tag CI keys: `{ci}:<uid>:<asset>`  
* Split pledge/un‑pledge streams per exchange (`pledge:<ex>`).  
* Use pipelining for > 200 req/s producers.

---

**Tip:** Keep this file to ~300 words; update only the numbers—never paste big tables from other docs.

