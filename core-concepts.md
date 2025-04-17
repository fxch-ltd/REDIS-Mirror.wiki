# Core Concepts

This page defines the core primitives and responsibilities of the REDIS Mirror model. It focuses on key roles, data structures, and high-level message flows.

---

## Key Roles

**Wallet Service Provider (WSP):**
- Manages customer asset custody
- Publishes `Credit Request` messages for pledge or un-pledge
- Maintains CI keys to reflect granted trading credit
- Executes settlement only after confirmation from the Exchange

**Exchange:**
- Reads and validates incoming `Credit Request` messages
- Accepts or rejects pledge/un-pledge requests
- Maintains an internal credit record per user
- Sends settlement instructions after successful trade execution

---

## Credit Inventory (CI)

CI is the WSP’s authoritative record of how much trading credit it has granted to each user for a specific Exchange.

- Represented as a Redis key (`ci:<exchange>:<user>`)
- Written only by the WSP
- Read by both the WSP and Exchange
- Updated only after explicit acceptance by the Exchange

See [Credit Inventory Management](credit-inventory-management) for exact flow and key structure.

---

## Redis Streams

Streams are used for real-time communication between parties:

- `credit-request:<exchange>`: Carries pledge or un-pledge messages from WSP to Exchange
- `settlement:<exchange>`: Carries final settlement instructions
- Streams ensure ordered, append-only messaging with durability

For full technical structure and performance guidelines, refer to [Architecture](architecture).

---

## Pledge & Un-Pledge Lifecycle

The pledge process is initiated by the WSP, reviewed by the Exchange, and recorded via the CI key if accepted. The un-pledge process mirrors this flow.

For full process diagrams and CI mechanics, see:
- [Pledge Process](pledge-process)
- [Credit Inventory Management](credit-inventory-management)

