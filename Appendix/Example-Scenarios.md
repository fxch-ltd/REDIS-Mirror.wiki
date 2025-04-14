# Example Scenarios

This page illustrates real-world examples of how REDIS Mirror facilitates off-exchange trading between Wallet Service Providers (WSPs) and centralized Exchanges. These examples are not implementation prescriptions but help developers visualize the sequence of actions and data flows.

---

## Scenario 1: Alice Trades BTC on Binance Using Funds Held in Fireblocks

This scenario describes how Alice, whose BTC is held in custody by Fireblocks, uses Binance to trade without transferring assets on-chain.

### Step 1: Alice Pledges Assets to Binance

1. Alice holds BTC in her wallet in Fireblocks.
2. Alice creates a pledge in her WSP app for Binance, Fireblocks locks the requested BTC amount.
3. Fireblocks publishes a `Credit Request` message on the Redis stream to inform Binance of Alice’s pledge.
4. Binance reads the request, acknowledges it, and accepts the credit request.
5. Credit Inventory value is updated on both sides:
   - Binance credits Alice’s internal account in its own system.
   - Fireblocks updates the CI key in Redis to reflect the granted credit.

See [Credit Inventory Management](../Credit-Inventory-Management) for technical details, Redis key structure, and event flows.

```mermaid
sequenceDiagram
    participant Alice
    participant Fireblocks
    participant Binance

    Alice->>Fireblocks: Pledge BTC to Binance
    Fireblocks->>Binance: Publish Credit Request (Redis Stream)
    Binance-->>Fireblocks: Accept
    Fireblocks->>Redis: Update CI Key
```

### Step 2: Alice Places an Order on Binance

1. Alice uses the Binance trading interface (or API) to place a BTC/USDT sell order.
2. Binance matches her order with a buyer.
3. Binance debits Alice’s credited balance and allocates the BTC to the counterparty.

```mermaid
sequenceDiagram
    participant Alice
    participant Binance

    Alice->>Binance: Place sell order
    Binance->>Binance: Match order and update internal balances
```

### Step 3: Binance Settles Funds with Fireblocks

1. At end-of-day (or when a predefined threshold is met), Binance initiates a settlement process.
2. Binance prepares an instruction to Fireblocks to release or move the BTC corresponding to Alice’s trade.
3. Fireblocks validates the settlement instruction and debits Alice’s pledge vault.
4. Fireblocks executes the asset transfer to the counterparty or to a settlement address provided by Binance.
5. Binance clears Alice’s internal credited balance.

```mermaid
sequenceDiagram
    participant Binance
    participant Fireblocks

    Binance->>Fireblocks: Send settlement request
    Fireblocks->>Fireblocks: Validate and debit pledge vault
    Fireblocks->>Blockchain: Transfer BTC
    Fireblocks->>Binance: Confirm
```

---

## Scenario 2: Bob Cancels a Pledge Before Trading

This scenario shows what happens when a pledge is initiated but not used for trading.

### Step 1: Bob Pledges Funds to Kraken

1. Bob holds ETH in his wallet at Fireblocks.
2. Bob initiates a pledge to Kraken for 10 ETH.
3. Fireblocks locks the ETH in a pledge vault and publishes a Credit Request to Kraken.
4. Kraken accepts the pledge and grants Bob trading credit.
5. Fireblocks records the granted credit in the CI key in Redis.

See [Credit Inventory Management](../Credit-Inventory-Management) for a full explanation of CI mechanics and reconciliation roles.

```mermaid
sequenceDiagram
    participant Bob
    participant Fireblocks
    participant Kraken

    Bob->>Fireblocks: Pledge ETH to Kraken
    Fireblocks->>Kraken: Publish Credit Request
    Kraken-->>Fireblocks: Accept
    Fireblocks->>Redis: Update CI Key
```

### Step 2: Bob Changes His Mind

1. Before placing any orders, Bob decides to cancel the pledge.
2. Bob submits an un-pledge request in the Fireblocks app.
3. Fireblocks publishes a new Credit Request (un-pledge) to Kraken.
4. Kraken acknowledges and accepts the un-pledge.
5. Fireblocks updates the CI key to reflect the reduced credit, and the ETH is unlocked.

Un-pledge flows follow the same logic and responsibility split outlined in the [Credit Inventory Management](../Credit-Inventory-Management) page.

```mermaid
sequenceDiagram
    participant Bob
    participant Fireblocks
    participant Kraken

    Bob->>Fireblocks: Request un-pledge
    Fireblocks->>Kraken: Publish un-pledge request
    Kraken-->>Fireblocks: Accept
    Fireblocks->>Redis: Update CI Key
    Fireblocks->>Fireblocks: Unlock pledged ETH
```

---

These scenarios demonstrate the full lifecycle of pledging, credit issuance, trading, and settlement. For implementation details, consult:

- [Pledge Process](../Pledge-Process)
- [Credit Inventory Management](../Credit-Inventory-Management)
- [Settlement Process](../Settlement-Process)

