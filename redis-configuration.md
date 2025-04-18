# Redis Configuration — REDIS Mirror

> For cluster & auto‑scaling details, see **scaling-considerations.md**.  
> For full ACL patterns, see **security-model.md**.

---

## 1  Required Redis Versions

| Minimum | Recommended | Key Features |
|---------|-------------|--------------|
| **5.0** | 6.2+ | Streams (`XADD`), ACL, client‑side cache, I/O threads |

---

## 2  Reference Topology

~~~mermaid
flowchart LR
    subgraph "WSP"
        APP[WSP App] --> WSPREDIS[Primary Redis]
    end
    WSPREDIS -->|Replication| REPLICA[Stream‑Writeable Replica]
    subgraph "Exchange"
        EXAPP[Exchange App] -->|Writes streams / Reads CI| REPLICA
    end
    APP <-->|Sub to streams| REPLICA
~~~
*Figure 1 – topology with stream‑writeable replica*

---

## 3  Quick‑Start Config Snippets

### 3.1 WSP Primary

~~~conf
port 6379
bind 127.0.0.1
requirepass "<wsp‑pass>"

# persistence
appendonly yes
appendfsync everysec

# memory
maxmemory 4gb
maxmemory-policy allkeys-lru

# keyspace notifications (pledge / CI updates)
notify-keyspace-events KEA
~~~

### 3.2 Stream‑Writeable Replica

~~~conf
port 6379
bind 0.0.0.0
replicaof <wsp‑host> 6379
masterauth "<wsp‑pass>"

replica-read-only no          # allow controlled writes
requirepass "<replica‑pass>"

appendonly yes
appendfsync everysec
maxmemory 4gb
notify-keyspace-events KEA
~~~

---

## 4  ACL Cheat‑Sheet (Replica)

| Actor | Allowed Commands | Key Patterns |
|-------|------------------|--------------|
| **exchange** | `AUTH PING INFO XADD XRANGE XREAD* XACK GET` | `exchange:stream:*`, `CI:*` |
| **wsp** | `+@all -@dangerous` | `*` |
| **default** | off | — |

~~~acl
user default off
user exchange on ><ex‑pwd> ~exchange:stream:* ~CI:* -@all +xadd +xrange +xread +xack +get +auth +ping +info
user wsp      on ><wsp‑pwd> ~* +@all -@dangerous
~~~

---

## 5  Performance Knobs

| Area | Setting | Typical |
|------|---------|---------|
| Stream node size | `stream-node-max-bytes` | 4096 |
| Stream trim | `XADD ... MAXLEN ~ 1000` | per stream |
| I/O threads (6+) | `io-threads` | 4 |
| Output buffer | `client-output-buffer-limit normal 0 0 0` | disable limits |

> **Alert**   Set `stream-consumer-group-max-lag 1000` to page Ops when an Exchange consumer stalls.

---

## 6  Security Hardening

* Enable **TLS** (`tls-port`, `tls-replication yes`) – replica often lives in a DMZ.  
* Expose the replica only to authorised Exchange CIDR.  
* Watch `ACL LOG` for denied commands.  
* Firewall: inbound 6379/6380 allowed from WSP + Exchange only.

---

## 7  Backup & Restore

~~~conf
save 900 1
save 300 10
save 60 10000
dir /var/lib/redis/backup     # mount on durable storage
~~~

Lightweight Bash helper:

~~~bash
#!/usr/bin/env bash
set -e
TS=$(date +%Y%m%d%H%M)
redis-cli -a "$REDIS_PASS" SAVE
cp /var/lib/redis/dump.rdb /backup/redis_$TS.rdb && gzip /backup/redis_$TS.rdb
find /backup -name 'redis_*.rdb.gz' -mtime +7 -delete
~~~

---

## 8  Monitoring Essentials

| Metric | Warn | Crit |
|--------|------|------|
| Memory usage | 80 % | 90 % |
| Command latency | 1 ms | 10 ms |
| Replication lag | 5 s | 30 s |
| ACL rejects | >0 | >10 / min |
| Stream length | 10 k | 100 k |

Export via **redis_exporter**; Grafana dashboard ID 763.

---

## 9  Troubleshooting Quick‑Table

| Symptom | Likely Cause | First Fix |
|---------|--------------|-----------|
| `NOPERM` errors | ACL pattern mismatch | `ACL LOG`, adjust rules |
| Replica “READ‑ONLY” error | `replica-read-only yes` | set to **no** |
| High memory | growing streams | trim / raise `maxmemory` |
| Stream backlog | slow consumer | scale workers / check lag |

---

### Summary

Keep the replica **writable but locked‑down**, trim streams aggressively, and watch ACL rejects.  
These baseline settings get REDIS Mirror into production with room to scale in the docs you pushed to *scaling‑considerations.md*.

