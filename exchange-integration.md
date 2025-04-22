# Exchange Integration Guide for REDIS Mirror

This document provides a comprehensive step-by-step guide for exchanges to integrate with the REDIS Mirror standard. It covers implementation details, code patterns, testing procedures, and operational considerations.

> _For overall system architecture and role mapping, see the [Architecture](architecture) page._

---

## Integration Overview

Integrating an exchange with REDIS Mirror involves several key components:
- A Redis client capable of reading/writing to streams
- A credit management module to process pledges and CI updates
- A reconciliation service to track settlement completion

These components interact with your internal account, risk, and settlement systems.

---

## Integration Steps

### Step 1: Set Up Redis Client

First, establish a connection to the Redis infrastructure. Below are examples in different programming languages:

#### Python Example

```python
# Redis client setup using redis-py
import redis
from redis.sentinel import Sentinel

class RedisMirrorClient:
    def __init__(self, host, port, password, use_sentinel=False, sentinel_hosts=None):
        if use_sentinel and sentinel_hosts:
            self.sentinel = Sentinel(sentinel_hosts, socket_timeout=0.5)
            self.redis = self.sentinel.master_for(
                'mymaster', 
                socket_timeout=0.5,
                password=password
            )
        else:
            self.redis = redis.Redis(
                host=host,
                port=port,
                password=password,
                decode_responses=True,
                socket_timeout=5,
                socket_keepalive=True,
                socket_connect_timeout=10,
                health_check_interval=30
            )
    
    def get_connection(self):
        return self.redis
```

---

### Step 2: Consume Credit Request Stream

Listen to your dedicated stream (`credit-request:<exchange>`) for pledge or un-pledge instructions from WSPs.

### Step 3: Validate and Respond

For each credit request:
- Check if the WSP is authorized
- Verify user limits
- Accept or reject the pledge
- Respond by writing to your own Redis stream or message handler

---

### Step 4: Track Credit Inventory

Maintain an internal ledger of trading credit granted.
- Do **not** overwrite the WSP’s CI key
- Use internal mappings to track liability

---

### Step 5: Settlement Obligations  

At the end of each trading day, the Exchange compiles a Settlement Obligations report — detailing all User asset SOLD and amounts owed — and sends it via e‑mail to the User.  
- It is suggested that the email includes a CSV attachment of the obligations summary.  
- Timestamp and digital signature are advised.

---

## Testing & Audit Recommendations

- Test with looped pledges and un-pledges to verify idempotency
- Record every settlement instruction and CI update
- Implement out-of-band reconciliation based on your account system

---

For a full pledge-to-settlement flow, see:
- [Credit Inventory Management](credit-inventory-management)
- [Settlement Process](settlement-process)
