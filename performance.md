# Performance

In‑depth guidance on Redis Mirror performance: metrics, analysis, and optimizations.

## 1 · Scaling Philosophy

```mermaid
flowchart TD
  LOAD[Increasing Load] -->|"Triggers"| DECIDE[Scaling Decision]
  DECIDE -->|Horizontal| HZ[Add Nodes]
  DECIDE -->|Vertical| VT[Increase Resources]
  DECIDE -->|Cache| C[Enhanced Caching]
  DECIDE -->|Async| A[Queue Processing]
```

## 2 · Key Performance Metrics

| Metric                | Target          | Warning       | Critical      |
|-----------------------|-----------------|---------------|---------------|
| Throughput            | > 1 000 ops/s   | < 800 ops/s   | < 500 ops/s   |
| Latency               | < 100 ms        | > 200 ms      | > 500 ms      |
| Error Rate            | < 0.1 %         | > 0.5 %       | > 1 %         |
| Resource Utilization  | < 70 %          | > 80 %        | > 90 %        |
| Connection Count      | —               | > 80 % max    | > 90 % max    |
| Queue Depth           | < 100           | > 500         | > 1 000       |

## 3 · Performance Bottlenecks

```mermaid
flowchart TD
  PERF[Performance Issue] -->|Analyze| BOTTL[Identify Bottleneck]
  BOTTL -->|CPU| CPU[CPU Bound]
  BOTTL -->|MEM| MEM[Memory Bound]
  BOTTL -->|IO| IO[Disk I/O Bound]
  BOTTL -->|NET| NET[Network Bound]
  BOTTL -->|REDIS| RED[Redis Bound]
  
  CPU -->|Solution| CPU_SOL[Scale Compute]
  MEM -->|Solution| MEM_SOL[Increase Memory]
  IO -->|Solution| IO_SOL[Optimize Storage]
  NET -->|Solution| NET_SOL[Improve Network]
  RED -->|Solution| RED_SOL[Scale Redis]
```

## 4 · Hot‑Key Mitigation & Pipelining

- Hash‑tag large CI keys (`{ci}:uid:asset`)  
- Split pledge streams per exchange  
- Use client‑side pipelining for high‑rate producers  

## 5 · Node Capacity Reference

| Node Type | Safe Ops/s | Max Memory | Notes |
|-----------|-----------:|-----------:|-------|
| Primary (WSP) | ~250 k | 4 GB | AOF everysec, no Lua |
| Stream‑Writeable Replica | ~180 k | 4 GB | `replica-read-only no` |
| Read‑Only Replica | ~300 k | 4 GB | Latency < 0.8 ms |

*Scale‑out once ops/s exceed 70% of safe value.*

## 6 · Fine‑Tuning Checkpoints

- Memory limits (`maxmemory`, eviction policies)  
- Client‑output‑buffer thresholds  
- Connection pooling & timeouts  

## 7 · Further Reading

- [Scaling Considerations](scaling-considerations) — When and where to scale  
- [Capacity Cheat‑Sheet](capacity‑cheat‑sheet) — Single‑page thresholds & alerts  
- [Monitoring & Observability](monitoring-observability) — Logging, dashboards, alerting
