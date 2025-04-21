# Scaling Considerations

Overview: when to scale and best practices for architecture growth.  
For performance tuning details, see [Performance](performance).

---

## 1 · Guiding Principles

1. **Scale‑Out First**  
   Adding small nodes is safer than vertical "big‑box" upgrades.
2. **Stateless Services**  
   Keep application tiers stateless so orchestrators can move/clone pods freely.
3. **Push State to Redis Only**  
   Single source of truth → simpler HA/failover.
4. **Async Over Sync**  
   Off‑load non‑critical work (reports, exports) to background workers.
5. **Cache Close to Code**  
   Deploy local L2 caches to reduce hot‑key amplification under bursty loads.

---

## 2 · When to Scale?

| Signal                  | Rule of Thumb        | Typical Action                          |
|-------------------------|----------------------|-----------------------------------------|
| Redis memory > 80%      | Eviction before OOM  | Add shard / increase `maxmemory`       |
| Command p95 > 1 ms      | Retry risk           | Split traffic to read‑replicas          |
| Consumer lag rising     | Backlog > 1 min      | Scale consumers (HPA on lag)            |
| CI reconciliation > 5 s | Job timeout          | Pin dedicated Redis cluster for CI      |

All thresholds are repeated in the [Capacity Cheat‑Sheet](capacity‑cheat‑sheet) for quick ops checks.

---

## 3 · Scaling Strategies

### 3.1 Data‑Plane Topologies

| Need                             | Topology                    | Notes                                  |
|----------------------------------|-----------------------------|----------------------------------------|
| Single‑region, low‑latency reads | **[Master‑Replica Set](architecture#redis-masterreplica-set)** | Standard REDIS Mirror deployment (see Architecture)     |
| Automatic fail‑over              | **Sentinel**                | Quorum outside primary AZ              |
| > 250k ops/s or > 100 GB memory  | **Redis Cluster**           | Hash‑slot sharding                     |
| Global read‑locality             | **Active‑Active CRDB**      | Last‑writer‑wins on conflict           |

### 3.2 Control‑Plane Modes

| Component               | Scaling Mode                   | Golden Signal            |
|-------------------------|--------------------------------|--------------------------|
| Stream Consumers        | Horizontal (HPA on lag)        | Pending IDs              |
| REST/gRPC APIs          | Horizontal stateless           | p95 latency              |
| Vault/Custody Bridges   | Vertical (I/O‑bound)           | IOPS / calls per second  |
| Risk Engine             | Sharded by portfolio           | Calculation latency      |

Stateless pods share nothing; stateful pods write deltas to Redis every commit.

---

## 4 · Peak‑Load Playbook

> _"If you can't scale in 5 minutes, you're under‑provisioned."_

1. Auto‑scale consumers when `stream.pending > 500`  
2. Enable local L2 caches (LRU, 5 min TTL)  
3. Throttle new pledges (HTTP 429) at Redis CPU > 85%  
4. De‑prioritize exports to a low‑priority queue  
5. Verify shard balance: `CLUSTER INFO` → `cluster_slots_ok`  

---

## 5 · Cross‑Region & DR

* Use **Active‑Passive** (async) replication unless the exchange runs matching engines in multiple regions  
* Keep **Sentinel quorum** in a *third* region to break tie‑split  
* Nightly **RDB + AOF combo snapshots** to object storage; aim for < 15 min restore  

---

## 6 · Monitoring at a Glance

Track these core metrics in your observability stack:

- `redis_cpu`, `redis_memory`, `redis_connected_clients`  
- `mirror_stream_lag{type=credit|settlement}`  
- `ci_mismatch_total` (reconciliation gauge)  
- `hpa_replicas{deployment=*}`  

Prometheus alert rules shipped in `monitoring/redis-mirror-rules.yml`.

---

## 7 · Further Reading

- [Performance](performance) — Deep‑dive on metrics, bottlenecks, and tuning  
- [Capacity Cheat‑Sheet](capacity‑cheat‑sheet) — Single‑page thresholds & alerts  
- [Monitoring & Observability](monitoring-observability) — Logging, dashboards, alerting
