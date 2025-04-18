# Extended Error Patterns

Deep‑dive appendix with full taxonomies, recovery patterns, and code snippets removed from the primary page. Intended for engineers integrating **REDIS Mirror**.

> 🔙 Return to summary: [Error Handling](error-handling)

---

## Redis Data Errors

~~~mermaid
flowchart TD
    DATA[Redis Data Error] -->|"Type"| MISSING[Missing Key]
    DATA -->|"Type"| INVALID[Invalid Format]
    DATA -->|"Type"| STALE[Stale Data]
    DATA -->|"Type"| CORRUPT[Corrupt Data]

    MISSING -->|"Handle"| DEFAULT[Default Value]
    INVALID -->|"Handle"| PARSE[Parse Best‑Effort]
    STALE -->|"Handle"| REFRESH[Refresh Data]
    CORRUPT -->|"Handle"| REBUILD[Rebuild]

    DEFAULT --> LOG1[Log]
    PARSE   --> LOG2[Log]
    REFRESH --> VERIFY[Verify Freshness]
    REBUILD --> ALERT[Alert Ops]
~~~

### Handling Rules

| Error | Immediate Action |
|-------|------------------|
| **Missing key** | Create if authorised, else default & warn |
| **Invalid format** | Best‑effort parse, log, correct at source |
| **Stale data** | TTL every CI key; refresh on read |
| **Corrupt data** | Rebuild from ledger; alert SRE |

---

## Error‑Recovery Procedures

### Circuit‑Breaker Pattern

~~~python
class CircuitBreaker:
    CLOSED, OPEN, HALF = "closed", "open", "half_open"
    def __init__(self, failures=3, reset=60):
        ...
~~~

### Retry Decorator

~~~python
def retry(max_retries=3, initial=1.0, mult=2.0):
    ...
~~~

### Dead‑Letter Queue Consumer

~~~python
class DeadLetterQueue:
    def add_failed_operation(self, op_type, data, error=None):
        ...
    def process_dead_letter_queue(self, processor, batch=10):
        ...
~~~

---

## Structured Logging

Example entry:

~~~json
{
  "timestamp": "2025‑04‑17T14:05:33Z",
  "level": "ERROR",
  "service": "redis‑mirror",
  "component": "pledge‑manager",
  "message": "Failed to process pledge request",
  "error": { "type": "InsufficientAssets", "code": "E1001" },
  "context": { "userId": "295478", "asset": "BTC", "amount": "1.5" }
}
~~~

`StructuredLogger` helper (see `structured_logger.py`) outputs the above format.

---

## Monitoring & Alerting Quick Sheet

| Metric | Warn | Critical |
|--------|------|----------|
| Redis connection errors | > 5 / min | > 20 / min |
| Pledge success rate | < 95 % | < 90 % |
| DLQ size | > 10 | > 50 |

---

## Error Severity Matrix

~~~mermaid
flowchart TD
    ERR --> CRIT -->|"Immediate"| PAGE
    ERR --> HIGH -->|"<1 h"| RESP1
    ERR --> MED  -->|"<1 d"| RESP2
    ERR --> LOW  -->|"<1 w"| RESP3
~~~

---

## Standard Error Codes

| Code | Description | Severity |
|------|-------------|----------|
| **E1001** | Insufficient assets for pledge | Medium |
| **E2003** | Reconciliation failure | Critical |
| **E3002** | Redis connection refused | High |
| **E4004** | Corrupt data | High |

---

## Support & Post‑Mortems

~~~mermaid
flowchart TD
    DETECT --> TICKET --> TEAM --> ROOT --> FIX --> TEST --> CLOSE --> DOC
~~~

*(Incident → ticket → RCA → fix → documentation)*

---

## Change Log

*2025‑04‑17* – appendix created.

