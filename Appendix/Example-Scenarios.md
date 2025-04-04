# Redis Mirror Example Scenarios

This document provides detailed example scenarios for using Redis Mirror. These scenarios illustrate how Redis Mirror works in practice, covering both the 1:1 Off-Exchange Model and the FXCH Leveraged Model.

## Scenario 1: Basic Pledge and Trade (1:1 Off-Exchange Model)

This scenario demonstrates the basic pledge and trade process in the 1:1 Off-Exchange Model.

### Actors

- **Alice**: A user with assets at WSP
- **Acme WSP**: Alice's Wallet Service Provider
- **Binance**: An exchange implementing Redis Mirror

### Scenario Steps

#### Step 1: Alice Pledges Assets

Alice wants to trade on Binance without transferring her assets to the exchange. She has 1.5 BTC at Acme WSP and wants to pledge it for trading on Binance.

```mermaid
sequenceDiagram
    participant Alice
    participant Acme as Acme WSP
    participant Redis
    participant Binance
    
    Alice->>Acme: Request pledge of 1.5 BTC
    Acme->>Acme: Validate Alice's permissions
    Acme->>Acme: Check BTC availability (1.5 BTC)
    Acme->>Acme: Lock 1.5 BTC in vault
    Acme->>Redis: Publish pledge request
    Redis->>Binance: Notify of pledge request
    
    Binance->>Binance: Validate pledge request
    Binance->>Binance: Check credit limits
    
    Binance->>Binance: Credit Alice's account with 1.5 BTC
    Binance->>Binance: Record double-entry CI
    Binance->>Redis: Send pledge acceptance
    Redis->>Acme: Relay pledge acceptance
    Acme->>Alice: Confirm pledge accepted
```

**Redis Operations:**

1. Acme WSP publishes pledge request:
```
PUBLISH custodian:acme:pledge '{"id":"pledge-123","type":"pledge_request","timestamp":1680566400,"data":{"userId":"alice","assetId":"BTC","amount":"1.5","requestId":"req-789"}}'
```

2. Acme WSP adds pledge event to stream:
```
XADD custodian:acme:stream * type pledge_request user_id alice asset_id BTC amount 1.5 request_id req-789
```

3. Acme WSP stores pledge in Redis:
```
HSET pledge:123 id "123" user_id "alice" custodian_id "acme" asset_id "BTC" amount "1.5" status "pending" created_at "1680566400"
ZADD custodian:acme:user:alice:pledges 1680566400 "123"
```

4. Binance sends pledge acceptance:
```
PUBLISH exchange:binance:pledge_response '{"id":"response-123","type":"pledge_response","timestamp":1680566410,"data":{"userId":"alice","assetId":"BTC","amount":"1.5","requestId":"req-789","status":"accepted","reason":null}}'
```

5. Binance adds credit event to stream:
```
XADD exchange:binance:stream * type credit_issued user_id alice asset_id BTC amount 1.5 request_id req-789
```

6. Binance stores credit in Redis:
```
HSET credit:456 id "456" user_id "alice" custodian_id "acme" exchange_id "binance" asset_id "BTC" amount "1.5" created_at "1680566410"
ZADD exchange:binance:user:alice:credit 1680566410 "456"
```

7. Acme WSP updates pledge status:
```
HSET pledge:123 status "confirmed" updated_at "1680566420"
```

#### Step 2: Alice Trades on Binance

Alice now has 1.5 BTC credited to her account on Binance. She decides to sell 1.0 BTC for USDT.

```mermaid
sequenceDiagram
    participant Alice
    participant Binance
    participant Account as Account System
    participant Trading as Trading System
    
    Alice->>Binance: Login to trading session
    Binance->>Account: Retrieve account balances
    Account->>Binance: Return credited balances (1.5 BTC)
    Binance->>Alice: Display available balances
    
    Alice->>Binance: Submit order to sell 1.0 BTC for USDT
    Binance->>Account: Check available balance
    Account->>Binance: Confirm balance available
    Binance->>Trading: Execute trade
    Trading->>Account: Update balances (0.5 BTC, 50000 USDT)
    Account->>Binance: Confirm balance update
    Binance->>Alice: Confirm trade execution
    
    Alice->>Binance: View updated balances
    Binance->>Account: Retrieve updated balances
    Account->>Binance: Return updated balances (0.5 BTC, 50000 USDT)
    Binance->>Alice: Display updated balances
```

**Redis Operations:**

1. Binance updates Alice's account balances:
```
HSET exchange:binance:user:alice:balances BTC "0.5" USDT "50000"
```

2. Binance adds trade event to stream:
```
XADD exchange:binance:stream * type trade user_id alice sell_asset BTC sell_amount 1.0 buy_asset USDT buy_amount 50000
```

#### Step 3: End-of-Day Settlement

At the end of the trading day (5pm NY time), Binance initiates settlement with Acme WSP.

```mermaid
sequenceDiagram
    participant Binance
    participant Settlement as Settlement System
    participant Redis
    participant Acme as Acme WSP
    participant Alice
    
    Note over Binance: End of Trading Day (5pm NY)
    
    Binance->>Settlement: Trigger EOD settlement
    Settlement->>Settlement: Calculate net positions
    Settlement->>Settlement: Generate settlement report
    
    Settlement->>Redis: Publish settlement report
    Redis->>Acme: Forward settlement report
    Acme->>Alice: Notify settlement initiated
    
    Acme->>Acme: Prepare for settlement
    Acme->>Binance: Transfer 1.0 BTC to Binance
    Binance->>Binance: Reduce Credit Inventory by 1.0 BTC
    Binance->>Acme: Transfer 50000 USDT to Acme
    Acme->>Alice: Credit 50000 USDT to Alice
    
    Binance->>Redis: Publish settlement completion
    Redis->>Acme: Forward settlement completion
    Acme->>Alice: Notify settlement completed
```

**Redis Operations:**

1. Binance publishes settlement report:
```
PUBLISH exchange:binance:settlement '{"id":"settlement-123","type":"settlement_report","timestamp":1680566420,"data":{"settlementDate":"2023-04-04","positions":{"alice":{"BTC":"-1.0","USDT":"50000"}}}}'
```

2. Binance adds settlement event to stream:
```
XADD settlement * type settlement_initiated exchange_id binance custodian_id acme settlement_date 2023-04-04
```

3. Binance stores settlement in Redis:
```
HSET settlement:123 id "123" custodian_id "acme" exchange_id "binance" settlement_date "2023-04-04" status "initiated" created_at "1680566420"
HSET settlement:123:positions:alice:BTC amount "-1.0"
HSET settlement:123:positions:alice:USDT amount "50000"
```

4. Binance updates credit inventory:
```
HSET credit:456 amount "0.5" updated_at "1680566430"
```

5. Binance updates settlement status:
```
HSET settlement:123 status "completed" updated_at "1680566440"
```

6. Binance publishes settlement completion:
```
PUBLISH exchange:binance:settlement_completion '{"id":"settlement-123","type":"settlement_completion","timestamp":1680566440,"data":{"settlementDate":"2023-04-04","status":"completed"}}'
```

## Scenario 2: Leveraged Trading (FXCH Leveraged Model)

This scenario demonstrates leveraged trading across multiple exchanges using the FXCH Leveraged Model.

### Actors

- **Bob**: A user with assets at WSP
- **Acme WSP**: Bob's Wallet Service Provider
- **FXCH**: The intermediary between Bob and exchanges
- **Binance**: An exchange implementing Redis Mirror
- **Kraken**: Another exchange implementing Redis Mirror

### Scenario Steps

#### Step 1: Bob Pledges Assets to FXCH

Bob wants to trade on multiple exchanges with leverage. He has 1.0 BTC at Acme WSP and wants to pledge it to FXCH.

```mermaid
sequenceDiagram
    participant Bob
    participant Acme as Acme WSP
    participant FXCH
    participant Redis
    
    Bob->>Acme: Request pledge of 1.0 BTC to FXCH
    Acme->>Acme: Validate Bob's permissions
    Acme->>Acme: Check BTC availability (1.0 BTC)
    Acme->>Acme: Lock 1.0 BTC in vault
    Acme->>FXCH: Notify of pledge
    
    FXCH->>FXCH: Compute portfolio margin
    FXCH->>FXCH: Calculate credit limits (3.0 BTC equivalent)
    FXCH->>Bob: Confirm pledge accepted
```

**Redis Operations:**

1. Acme WSP stores pledge in Redis:
```
HSET pledge:123 id "123" user_id "bob" custodian_id "acme" asset_id "BTC" amount "1.0" status "confirmed" created_at "1680566400"
ZADD custodian:acme:user:bob:pledges 1680566400 "123"
```

2. FXCH stores portfolio calculation in Redis:
```
HSET fxch:portfolio:bob margin_ratio "3.0" credit_limit "3.0" base_currency "BTC" created_at "1680566410"
```

#### Step 2: FXCH Requests Credit from Exchanges

FXCH now requests credit from multiple exchanges based on Bob's portfolio margin calculation.

```mermaid
sequenceDiagram
    participant FXCH
    participant Redis
    participant Binance
    participant Kraken
    
    FXCH->>Redis: Publish credit request to Binance
    Redis->>Binance: Notify of credit request
    Binance->>Binance: Validate credit request
    Binance->>Binance: Check credit limits
    Binance->>Binance: Credit FXCH sub-account with 2.0 BTC
    Binance->>Redis: Send credit acceptance
    Redis->>FXCH: Relay credit acceptance
    
    FXCH->>Redis: Publish credit request to Kraken
    Redis->>Kraken: Notify of credit request
    Kraken->>Kraken: Validate credit request
    Kraken->>Kraken: Check credit limits
    Kraken->>Kraken: Credit FXCH sub-account with 1.0 BTC
    Kraken->>Redis: Send credit acceptance
    Redis->>FXCH: Relay credit acceptance
    
    FXCH->>Bob: Confirm credit established
```

**Redis Operations:**

1. FXCH publishes credit request to Binance:
```
PUBLISH exchange:binance:credit_request '{"id":"credit-123","type":"credit_request","timestamp":1680566420,"data":{"userId":"fxch","subAccountId":"bob","assetId":"BTC","amount":"2.0","requestId":"req-789"}}'
```

2. Binance stores credit in Redis:
```
HSET credit:456 id "456" user_id "fxch" sub_account_id "bob" exchange_id "binance" asset_id "BTC" amount "2.0" created_at "1680566430"
ZADD exchange:binance:user:fxch:credit 1680566430 "456"
```

3. FXCH publishes credit request to Kraken:
```
PUBLISH exchange:kraken:credit_request '{"id":"credit-124","type":"credit_request","timestamp":1680566440,"data":{"userId":"fxch","subAccountId":"bob","assetId":"BTC","amount":"1.0","requestId":"req-790"}}'
```

4. Kraken stores credit in Redis:
```
HSET credit:457 id "457" user_id "fxch" sub_account_id "bob" exchange_id "kraken" asset_id "BTC" amount "1.0" created_at "1680566450"
ZADD exchange:kraken:user:fxch:credit 1680566450 "457"
```

#### Step 3: Bob Trades on Multiple Exchanges

Bob now has credit on both Binance and Kraken. He decides to trade on both exchanges.

```mermaid
sequenceDiagram
    participant Bob
    participant FXCH
    participant Binance
    participant Kraken
    
    Bob->>FXCH: View available credit
    FXCH->>Bob: Display credit (2.0 BTC on Binance, 1.0 BTC on Kraken)
    
    Bob->>Binance: Submit order to sell 1.5 BTC for ETH
    Binance->>Binance: Execute trade
    Binance->>Redis: Publish position update
    Redis->>FXCH: Notify of position update
    FXCH->>FXCH: Recalculate portfolio risk
    
    Bob->>Kraken: Submit order to sell 0.5 BTC for USDT
    Kraken->>Kraken: Execute trade
    Kraken->>Redis: Publish position update
    Redis->>FXCH: Notify of position update
    FXCH->>FXCH: Recalculate portfolio risk
    
    FXCH->>Bob: Update available credit
```

**Redis Operations:**

1. Binance updates position and publishes update:
```
HSET exchange:binance:user:fxch:sub_account:bob:positions BTC "-1.5" ETH "30.0"
PUBLISH exchange:binance:position_update '{"id":"position-123","type":"position_update","timestamp":1680566460,"data":{"userId":"fxch","subAccountId":"bob","positions":{"BTC":"-1.5","ETH":"30.0"}}}'
```

2. Kraken updates position and publishes update:
```
HSET exchange:kraken:user:fxch:sub_account:bob:positions BTC "-0.5" USDT "25000"
PUBLISH exchange:kraken:position_update '{"id":"position-124","type":"position_update","timestamp":1680566470,"data":{"userId":"fxch","subAccountId":"bob","positions":{"BTC":"-0.5","USDT":"25000"}}}'
```

3. FXCH updates portfolio risk calculation:
```
HSET fxch:portfolio:bob margin_ratio "2.5" credit_limit "2.5" base_currency "BTC" updated_at "1680566480"
```

#### Step 4: End-of-Day Settlement

At the end of the trading day, FXCH manages settlement across both exchanges.

```mermaid
sequenceDiagram
    participant FXCH
    participant Redis
    participant Binance
    participant Kraken
    participant Acme as Acme WSP
    participant Bob
    
    Note over FXCH: End of Trading Day (5pm NY)
    
    FXCH->>FXCH: Calculate net positions
    FXCH->>Redis: Request position data from Binance
    Redis->>Binance: Forward position request
    Binance->>Redis: Publish position data
    Redis->>FXCH: Forward position data
    
    FXCH->>Redis: Request position data from Kraken
    Redis->>Kraken: Forward position request
    Kraken->>Redis: Publish position data
    Redis->>FXCH: Forward position data
    
    FXCH->>FXCH: Consolidate positions
    FXCH->>FXCH: Generate settlement report
    FXCH->>Redis: Publish settlement report
    Redis->>Binance: Forward settlement report
    Redis->>Kraken: Forward settlement report
    
    FXCH->>Binance: Transfer ETH to FXCH Master
    Binance->>Binance: Update Master account
    FXCH->>Kraken: Transfer USDT to FXCH Master
    Kraken->>Kraken: Update Master account
    
    FXCH->>Binance: Deposit 1.5 BTC to Master
    FXCH->>Kraken: Deposit 0.5 BTC to Master
    
    Binance->>Binance: Reduce FXCH Credit Inventory
    Kraken->>Kraken: Reduce FXCH Credit Inventory
    
    FXCH->>Acme: Request 1.0 BTC withdrawal
    Acme->>Acme: Process withdrawal
    Acme->>FXCH: Confirm withdrawal
    
    FXCH->>Bob: Transfer ETH and USDT
    FXCH->>Bob: Confirm settlement complete
```

**Redis Operations:**

1. FXCH publishes settlement report:
```
PUBLISH fxch:settlement '{"id":"settlement-123","type":"settlement_report","timestamp":1680566490,"data":{"settlementDate":"2023-04-04","positions":{"bob":{"BTC":"-2.0","ETH":"30.0","USDT":"25000"}}}}'
```

2. FXCH adds settlement event to stream:
```
XADD settlement * type settlement_initiated fxch_id fxch settlement_date 2023-04-04
```

3. FXCH stores settlement in Redis:
```
HSET settlement:123 id "123" fxch_id "fxch" settlement_date "2023-04-04" status "initiated" created_at "1680566490"
HSET settlement:123:positions:bob:BTC amount "-2.0"
HSET settlement:123:positions:bob:ETH amount "30.0"
HSET settlement:123:positions:bob:USDT amount "25000"
```

4. Binance and Kraken update credit inventory:
```
HSET credit:456 amount "0.0" updated_at "1680566500"
HSET credit:457 amount "0.0" updated_at "1680566500"
```

5. FXCH updates settlement status:
```
HSET settlement:123 status "completed" updated_at "1680566510"
```

## Scenario 3: Error Handling and Recovery

This scenario demonstrates error handling and recovery in Redis Mirror.

### Actors

- **Charlie**: A user with assets at WSP
- **Acme WSP**: Charlie's Wallet Service Provider
- **Binance**: An exchange implementing Redis Mirror

### Scenario Steps

#### Step 1: Charlie Pledges Assets

Charlie wants to pledge 2.0 BTC, but only has 1.5 BTC available.

```mermaid
sequenceDiagram
    participant Charlie
    participant Acme as Acme WSP
    participant Redis
    participant Binance
    
    Charlie->>Acme: Request pledge of 2.0 BTC
    Acme->>Acme: Validate Charlie's permissions
    Acme->>Acme: Check BTC availability (1.5 BTC)
    Acme->>Charlie: Notify insufficient assets
    
    Charlie->>Acme: Request pledge of 1.5 BTC
    Acme->>Acme: Validate Charlie's permissions
    Acme->>Acme: Check BTC availability (1.5 BTC)
    Acme->>Acme: Lock 1.5 BTC in vault
    Acme->>Redis: Publish pledge request
    Redis->>Binance: Notify of pledge request
    
    Binance->>Binance: Validate pledge request
    Binance->>Binance: Check credit limits
    
    Binance->>Binance: Credit Charlie's account with 1.5 BTC
    Binance->>Binance: Record double-entry CI
    Binance->>Redis: Send pledge acceptance
    Redis->>Acme: Relay pledge acceptance
    Acme->>Charlie: Confirm pledge accepted
```

**Redis Operations:**

1. Acme WSP logs error:
```
LPUSH custodian:acme:errors '{"type":"insufficient_assets","userId":"charlie","assetId":"BTC","requested":"2.0","available":"1.5","timestamp":1680566400}'
```

2. Acme WSP publishes pledge request:
```
PUBLISH custodian:acme:pledge '{"id":"pledge-123","type":"pledge_request","timestamp":1680566410,"data":{"userId":"charlie","assetId":"BTC","amount":"1.5","requestId":"req-789"}}'
```

#### Step 2: Settlement Failure and Recovery

During settlement, there's a temporary network issue that causes a settlement failure.

```mermaid
sequenceDiagram
    participant Binance
    participant Settlement as Settlement System
    participant Redis
    participant Acme as Acme WSP
    participant Charlie
    
    Note over Binance: End of Trading Day (5pm NY)
    
    Binance->>Settlement: Trigger EOD settlement
    Settlement->>Settlement: Calculate net positions
    Settlement->>Settlement: Generate settlement report
    
    Settlement->>Redis: Publish settlement report
    Redis->>Acme: Forward settlement report
    Acme->>Charlie: Notify settlement initiated
    
    Acme->>Binance: Attempt to transfer BTC
    Note over Acme,Binance: Network issue occurs
    Binance->>Redis: Publish settlement failure
    Redis->>Acme: Forward settlement failure
    
    Note over Acme,Binance: Network issue resolved
    Acme->>Binance: Retry transfer
    Binance->>Binance: Reduce Credit Inventory
    Binance->>Redis: Publish settlement completion
    Redis->>Acme: Forward settlement completion
    Acme->>Charlie: Notify settlement completed
```

**Redis Operations:**

1. Binance publishes settlement failure:
```
PUBLISH exchange:binance:settlement_failure '{"id":"settlement-123","type":"settlement_failure","timestamp":1680566420,"data":{"settlementDate":"2023-04-04","reason":"network_issue"}}'
```

2. Binance adds error to dead letter queue:
```
LPUSH exchange:binance:dlq '{"type":"settlement_failure","settlementId":"settlement-123","timestamp":1680566420,"reason":"network_issue"}'
```

3. Binance implements circuit breaker:
```
SET exchange:binance:circuit_breaker:settlement "open" EX 60
```

4. After network issue is resolved, Binance publishes settlement completion:
```
PUBLISH exchange:binance:settlement_completion '{"id":"settlement-123","type":"settlement_completion","timestamp":1680566480,"data":{"settlementDate":"2023-04-04","status":"completed"}}'
```

## Scenario 4: Scaling for High Volume

This scenario demonstrates scaling Redis Mirror for high volume.

### Actors

- **Exchange**: A high-volume exchange implementing Redis Mirror
- **WSPs**: Multiple WSPs connected to the exchange

### Scenario Steps

#### Step 1: Horizontal Scaling

The exchange experiences increasing load and decides to scale horizontally.

```mermaid
flowchart TD
    LB[Load Balancer] -->|"Route"| NODE1[Node 1]
    LB -->|"Route"| NODE2[Node 2]
    LB -->|"Route"| NODE3[Node 3]
    
    NODE1 -->|"Read/Write"| REDIS[Redis Cluster]
    NODE2 -->|"Read/Write"| REDIS
    NODE3 -->|"Read/Write"| REDIS
    
    subgraph REDIS
        MASTER1[Master 1] -->|"Replication"| REPLICA1[Replica 1]
        MASTER2[Master 2] -->|"Replication"| REPLICA2[Replica 2]
        MASTER3[Master 3] -->|"Replication"| REPLICA3[Replica 3]
    end
```

**Redis Operations:**

1. Configure Redis Cluster:
```
CLUSTER MEET 192.168.1.1 6379
CLUSTER MEET 192.168.1.2 6379
CLUSTER MEET 192.168.1.3 6379
```

2. Assign hash slots:
```
CLUSTER ADDSLOTS 0 1 2 ... 5460  # Master 1
CLUSTER ADDSLOTS 5461 5462 ... 10922  # Master 2
CLUSTER ADDSLOTS 10923 10924 ... 16383  # Master 3
```

#### Step 2: Caching

The exchange implements caching to reduce load on Redis.

```mermaid
flowchart TD
    CLIENT[Client] -->|"Request"| CACHE[Local Cache]
    CACHE -->|"Cache Hit"| CLIENT
    CACHE -->|"Cache Miss"| REDIS[Redis]
    REDIS -->|"Response"| CACHE
    CACHE -->|"Cached Response"| CLIENT
```

**Redis Operations:**

1. Implement local caching:
```java
// Java example with Caffeine
Cache<String, String> cache = Caffeine.newBuilder()
    .maximumSize(10_000)
    .expireAfterWrite(5, TimeUnit.MINUTES)
    .build();

String getValue(String key) {
    return cache.get(key, k -> {
        try (Jedis jedis = jedisPool.getResource()) {
            return jedis.get(k);
        }
    });
}
```

#### Step 3: Asynchronous Processing

The exchange implements asynchronous processing for non-critical operations.

```mermaid
flowchart TD
    CLIENT[Client] -->|"Request"| SERVICE[Service]
    SERVICE -->|"Critical Operation"| SYNC[Synchronous Processing]
    SERVICE -->|"Non-Critical Operation"| QUEUE[Message Queue]
    SYNC -->|"Response"| CLIENT
    QUEUE -->|"Process Later"| WORKER[Worker]
```

**Redis Operations:**

1. Implement message queue with Redis List:
```java
// Java example
void enqueueTask(Task task) {
    try (Jedis jedis = jedisPool.getResource()) {
        jedis.lpush("tasks", objectMapper.writeValueAsString(task));
    }
}

void processQueue() {
    try (Jedis jedis = jedisPool.getResource()) {
        while (true) {
            List<String> result = jedis.brpop(0, "tasks");
            Task task = objectMapper.readValue(result.get(1), Task.class);
            processTask(task);
        }
    }
}
```

## Scenario 5: Cross-Region Deployment

This scenario demonstrates a cross-region deployment of Redis Mirror.

### Actors

- **Exchange**: An exchange with global presence
- **WSPs**: WSPs in different regions

### Scenario Steps

#### Step 1: Multi-Region Architecture

The exchange deploys Redis Mirror across multiple regions.

```mermaid
flowchart TD
    DNS[Global DNS] -->|"Route"| REGION1[Region 1]
    DNS -->|"Route"| REGION2[Region 2]
    
    subgraph REGION1
        LB1[Load Balancer]
        APP1[Application Cluster]
        REDIS1[Redis Cluster]
    end
    
    subgraph REGION2
        LB2[Load Balancer]
        APP2[Application Cluster]
        REDIS2[Redis Cluster]
    end
    
    LB1 -->|"Route"| APP1
    APP1 -->|"Read/Write"| REDIS1
    
    LB2 -->|"Route"| APP2
    APP2 -->|"Read/Write"| REDIS2
    
    REDIS1 <-->|"Replication"| REDIS2
```

**Redis Operations:**

1. Configure cross-region replication:
```
# In Region 1
SLAVEOF no one
CONFIG SET masterauth "password"

# In Region 2
SLAVEOF region1-redis.example.com 6379
CONFIG SET masterauth "password"
```

#### Step 2: Regional Failover

The exchange implements regional failover for disaster recovery.

```mermaid
sequenceDiagram
    participant Monitor as Monitoring System
    participant DNS as Global DNS
    participant Region1 as Region 1
    participant Region2 as Region 2
    
    Monitor->>Region1: Health Check
    Region1--xMonitor: Failure Detected
    Monitor->>Monitor: Confirm Failure
    Monitor->>DNS: Update DNS Records
    DNS->>DNS: Route Traffic to Region 2
    Monitor->>Region2: Activate Primary Role
    Region2->>Region2: Promote Redis to Master
    Region2->>Monitor: Confirm Activation
```

**Redis Operations:**

1. Promote Region 2 Redis to master:
```
# In Region 2
SLAVEOF no one
```

## Summary

These example scenarios illustrate how Redis Mirror works in practice, covering:

1. **Basic Pledge and Trade**: The fundamental workflow in the 1:1 Off-Exchange Model
2. **Leveraged Trading**: Advanced trading across multiple exchanges with the FXCH Leveraged Model
3. **Error Handling and Recovery**: Handling errors and recovering from failures
4. **Scaling for High Volume**: Scaling Redis Mirror for high-volume scenarios
5. **Cross-Region Deployment**: Deploying Redis Mirror across multiple regions

These scenarios provide a practical understanding of Redis Mirror and can serve as a reference for implementation.