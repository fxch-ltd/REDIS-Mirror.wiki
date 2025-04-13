# Credit Inventory Management

This document explains how Credit Inventory (CI) is managed within REDIS Mirror to coordinate the amount of credit an Exchange has extended to a User, based on assets pledged at a Wallet Service Provider (WSP).

CI is not the Exchange’s internal credit record. The Exchange maintains its own proprietary ledger, which may or may not use Redis. Instead, CI is a Redis key written by the WSP only, reflecting the amount of credit the WSP believes the Exchange has granted. It is primarily used for passive reconciliation by the Exchange to confirm that both sides agree on the credit state.

## Process Summary: Credit Lifecycle

### 1. Pledge → Credit Creation

- The User (via the WSP) initiates a pledge of assets to a specific Exchange.
- The WSP publishes this Credit Request on a designated Redis Stream.
- The Exchange acknowledges the request, then accepts or rejects it (binary decision).
- If accepted, the Exchange updates its internal credit system and responds via Redis.
- The WSP immediately records the accepted credit in the CI key.
- If rejected, no change is made to the CI key, and the pledged assets are unlocked.

### 2. Un-Pledge → Credit Reduction

- The User (via the WSP) requests to un-pledge part or all of a prior pledge.
- The WSP again uses the Credit Request Stream to publish this.
- The Exchange acknowledges, then accepts or rejects the un-pledge.
- If accepted, the WSP decreases the CI value to match.
- If rejected, no change is made to the CI key, and the pledged funds remain locked.

At no point does the Exchange edit the CI key. It may read it only to compare with its own internal record.

## Redis Key Role and Ownership

| Key / Stream | Owner | Purpose |
|--------------|-------|---------|
| `custodian:{wspId}:user:{userId}:ci:{exchangeId}` | WSP only | CI Key: WSP’s view of granted credit |
| `custodian:{wspId}:stream` or `credit_request` stream | WSP | Publishes pledge and un-pledge requests |
| `exchange:{exchangeId}:stream` | Exchange | Publishes credit acceptance or rejection |

The naming convention for the credit request stream may vary, but its content clearly specifies pledge or un-pledge type and metadata.

## Redis CI Key Example (Set by WSP)

### CI Created (Credit Accepted)

```bash
HSET custodian:acme:user:alice:ci:binance \
  asset_id "BTC" \
  amount "1.5" \
  updated_at "1680566410"
```

### CI Reduced (Un-Pledge Accepted)

```bash
HSET custodian:acme:user:alice:ci:binance \
  amount "0.5" \
  updated_at "1680566500"
```

## Exchange’s Role in CI Management

- Reads credit request events from the WSP’s stream.
- Makes an accept or reject decision—no partial credits.
- Updates its own internal (non-Redis) credit record.
- Sends a response event over its own Redis stream.
- Optionally reads CI key from Redis for reconciliation.

## Developer Guidance

| Action | By | Detail |
|--------|----|--------|
| Publish pledge / un-pledge request | WSP | Via Redis stream (`credit_request`) |
| Respond to request (accept/reject) | Exchange | Via Redis stream |
| Update CI key | WSP only | Only after Exchange accepts |
| Read CI key | Exchange only | For comparison / reconciliation only |

## Design Principles

- Separation of responsibility: Only the WSP maintains the CI key.
- Binary control: The Exchange either fully accepts or rejects a request.
- Immutability of CI source: CI key reflects what WSP has been told, not a unilateral truth.
- Passive reconciliation: Exchange can verify if WSP's CI matches its internal credit allocation.

## See Also

- [Pledge Process](Pledge-Process)
- [Settlement Process](Settlement-Process)
- [Redis Key Standards](Redis-Key-Standards)
