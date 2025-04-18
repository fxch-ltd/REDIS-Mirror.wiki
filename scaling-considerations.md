# Scaling Considerations

This page tells **when** and **where** to scale a **REDIS Mirror** deployment.  
For command‑level tuning, see **[Scaling Performance Deep‑Dive](scaling-performance)**.  
For one‑page thresholds, open the **Capacity Cheat‑Sheet** (added to the `docs/` folder).

---

## 1 · Guiding Principles

| # | Principle | Why it matters |
|---|-----------|----------------|
| 1 | **Scale‑Out first** | Adding small nodes is safer than vertical “big‑box” upgrades |
| 2 | **Keep services stateless** | Lets the orchestrator move/clone pods freely |
| 3 | **Push state to Redis only** | Single source of truth → simpler HA / failover |
| 4 | **Async > sync** | Off‑loads non‑critical work (e‑mails, exports, reports) |
| 5 | **Cache close to code** | Reduces hot‑key amplification under bursty loads |

These map 1‑for‑1 to the architecture diagrams in *Scaling Performance* :contentReference[oaicite:0]{index=0}&#8203;:contentReference[oaicite:1]{index=1}.

---

## 2 · When to Scale?

| Signal | Rule of thumb | Typical Action |
|--------|---------------|----------------|
| **Redis memory** > 80 % | Eviction before OOM | Add shard / increase `maxmemory` |
| **Command latency** > 1 ms p95 | Experiencing rec. retries | Split traffic with read‑replicas |
| **Consumer lag** steadily rising | Settlement backlog > 1 min | Increase worker replicas |
| **CI reconciliation** > 5 s | EoD jobs time‑out | Pin a dedicated Redis Cluster for CI |

All thresholds are repeated in the **Cheat‑Sheet** for quick ops checks.

---

## 3 · Scaling the Data‑Plane (Redis)

### 3.1 Choose the topology

| Need | Topology | Notes |
|------|----------|-------|
| Low‑latency reads, single region | **Master + Replicas** | One write node only |
| Automatic fail‑over | **Sentinel** | Keep quorum outside the same AZ |
| > 250 k ops/s or > 100 GB | **Redis Cluster** | Hash‑slot based sharding |
| Global read‑locality | **Active‑Active (CRDB)** | Last‑writer‑wins on collisions |

See the decision matrix in *Scaling Performance* §“Redis options” :contentReference[oaicite:2]{index=2}&#8203;:contentReference[oaicite:3]{index=3}.

### 3.2 Hot‑Key Mitigation

1. Hash‑tag large CI keys (`{ci}:uid:asset`) so cluster keeps them together  
2. Split pledge/un‑pledge streams per exchange to avoid sequential ID contention  
3. Use client‑side batching (`pipelining`) for high‑rate producers

---

## 4 · Scaling the Control‑Plane (Apps)

| Component | Scaling mode | Golden signal |
|-----------|--------------|---------------|
| **Stream Consumers** | Horizontal (k8s `HPA` on lag) | Pending IDs |
| **REST / gRPC APIs** | Horizontal stateless | p95 latency |
| **Vault / Custody Bridges** | _Vertical_ (I/O‑bound) | IOPS / calls s⁻¹ |
| **Risk Engine (FXCH model)** | Sharded by portfolio | calc‑latency |

Stateless pods share nothing; stateful pods write deltas to Redis every commit.

---

## 5 · Peak‑Load Playbook

> _“If you can’t scale in 5 minutes, you’re under‑provisioned.”_

1. **Auto‑scale** consumer deployments on `stream.pending > 500`  
2. **Enable local L2 caches** (LRU, 5 min TTL) in quote engines  
3. **Throttle** new pledges with HTTP 429 once Redis hits 85 % CPU  
4. **De‑prioritise** PDF/CSV exports to a *low* queue  
5. **Check** shard balance (`CLUSTER INFO` → `cluster_slots_ok < slots`)

---

## 6 · Cross‑Region & DR

* Use **Active‑Passive** (async) replication unless the exchange runs matching engines in multiple regions.  
* Keep **Sentinel quorum** in a *third* region to break tie‑split.  
* Nightly **RDB + AOF combo snapshots** to object storage; aim for < 15 min restore.

_Design patterns & diagrams live in **Scaling Performance** §“Multi‑Region & DR”._

---

## 7 · Monitoring at a Glance

Metric families to chart:

* **redis_cpu**, **redis_memory**, **redis_connected_clients**  
* **mirror_stream_lag{type=credit|settlement}**  
* **ci_mismatch_total** (gauge exported by reconciliation job)  
* **hpa_replicas{deployment=*}** – spot autoscaling behaviour

Prom‑Alert rules are shipped in `monitoring/redis-mirror-rules.yml`.

---

## 8 · Further Reading

* **Scaling Performance Deep‑Dive** – algorithms, code, benchmarks  
* **Capacity Cheat‑Sheet** – single page of hard limits & alerts  
* **Monitoring & Observability** – logging pipelines and Grafana dashboards

