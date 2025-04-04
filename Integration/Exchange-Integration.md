# Exchange Integration Guide for Redis Mirror

This document provides a comprehensive step-by-step guide for exchanges to integrate with the Redis Mirror standard. It covers implementation details, code patterns, testing procedures, and operational considerations.

## Integration Overview

Integrating an exchange with Redis Mirror involves several key components:

```mermaid
flowchart TD
    subgraph "Exchange Systems"
        ACCOUNT[Account System]
        TRADING[Trading System]
        RISK[Risk Management]
        SETTLEMENT[Settlement System]
    end
    
    subgraph "Redis Mirror Components"
        ADAPTER[Redis Adapter]
        CREDIT[Credit Manager]
        RECONCILIATION[Reconciliation Engine]
    end
    
    ADAPTER -->|"Pledge Events"| CREDIT
    CREDIT -->|"Credit Updates"| ACCOUNT
    ACCOUNT -->|"Balance Updates"| TRADING
    TRADING -->|"Trading Activity"| SETTLEMENT
    SETTLEMENT -->|"Settlement Data"| RECONCILIATION
    RECONCILIATION -->|"Reconciliation Results"| SETTLEMENT
    SETTLEMENT -->|"Settlement Status"| ADAPTER
```

*Figure 1: Exchange integration components*

## Integration Steps

### Step 1: Set Up Redis Client

First, establish a connection to the Redis infrastructure. Below are examples in different programming languages:

#### Java Example

```java
// Redis client setup using Jedis
import redis.clients.jedis.*;

public class RedisMirrorClient {
    private JedisPool jedisPool;
    
    public RedisMirrorClient(String host, int port, String password) {
        JedisPoolConfig poolConfig = new JedisPoolConfig();
        poolConfig.setMaxTotal(128);
        poolConfig.setMaxIdle(32);
        poolConfig.setMinIdle(8);
        
        this.jedisPool = new JedisPool(poolConfig, host, port, 2000, password);
    }
    
    public Jedis getConnection() {
        return jedisPool.getResource();
    }
    
    public void close() {
        jedisPool.close();
    }
}
```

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

### Step 2: Implement Redis Adapter

The Redis Adapter is responsible for handling communication with the Redis layer:

```mermaid
flowchart LR
    subgraph "Redis Adapter"
        SUB[Subscription Handler]
        PUB[Publication Handler]
        PROC[Event Processor]
    end
    
    REDIS[Redis] -->|"Events"| SUB
    SUB -->|"Process"| PROC
    PROC -->|"Actions"| EXCHANGE[Exchange Systems]
    EXCHANGE -->|"Responses"| PROC
    PROC -->|"Publish"| PUB
    PUB -->|"Events"| REDIS
```

*Figure 2: Redis Adapter architecture*

#### Java Implementation Example

```java
// Redis Adapter implementation
public class RedisAdapter {
    private final RedisMirrorClient redisClient;
    private final CreditManager creditManager;
    private final ExecutorService executorService;
    
    public RedisAdapter(RedisMirrorClient redisClient, CreditManager creditManager) {
        this.redisClient = redisClient;
        this.creditManager = creditManager;
        this.executorService = Executors.newFixedThreadPool(10);
    }
    
    public void start() {
        // Start subscription thread
        executorService.submit(this::subscribeToEvents);
    }
    
    private void subscribeToEvents() {
        try (Jedis jedis = redisClient.getConnection()) {
            jedis.subscribe(new JedisPubSub() {
                @Override
                public void onMessage(String channel, String message) {
                    processEvent(channel, message);
                }
            }, "custodian:*:pledge", "custodian:*:settlement");
        }
    }
    
    private void processEvent(String channel, String message) {
        try {
            JsonNode eventData = new ObjectMapper().readTree(message);
            
            if (channel.contains(":pledge")) {
                processPledgeEvent(eventData);
            } else if (channel.contains(":settlement")) {
                processSettlementEvent(eventData);
            }
        } catch (Exception e) {
            logger.error("Error processing event", e);
        }
    }
    
    private void processPledgeEvent(JsonNode eventData) {
        String custodianId = eventData.get("custodianId").asText();
        String userId = eventData.get("userId").asText();
        String assetId = eventData.get("assetId").asText();
        BigDecimal amount = new BigDecimal(eventData.get("amount").asText());
        
        // Process pledge through credit manager
        boolean success = creditManager.processPledge(custodianId, userId, assetId, amount);
        
        // Publish response
        publishResponse(custodianId, userId, "pledge_response", success);
    }
    
    public void publishResponse(String custodianId, String userId, String eventType, boolean success) {
        try (Jedis jedis = redisClient.getConnection()) {
            String response = new ObjectMapper().writeValueAsString(Map.of(
                "custodianId", custodianId,
                "userId", userId,
                "eventType", eventType,
                "success", success,
                "timestamp", System.currentTimeMillis()
            ));
            
            jedis.publish("exchange:" + custodianId + ":" + eventType, response);
        } catch (Exception e) {
            logger.error("Error publishing response", e);
        }
    }
}
```

### Step 3: Implement Credit Manager

The Credit Manager handles credit inventory and processes pledge requests:

```mermaid
flowchart TD
    ADAPTER[Redis Adapter] -->|"Pledge Request"| CREDIT[Credit Manager]
    CREDIT -->|"Validate"| LIMITS[Credit Limits]
    CREDIT -->|"Record"| INVENTORY[Credit Inventory]
    CREDIT -->|"Update"| ACCOUNT[Account System]
    CREDIT -->|"Response"| ADAPTER
```

*Figure 3: Credit Manager workflow*

#### Java Implementation Example

```java
// Credit Manager implementation
public class CreditManager {
    private final AccountService accountService;
    private final CreditInventoryRepository inventoryRepository;
    private final CreditLimitService limitService;
    
    public CreditManager(
        AccountService accountService,
        CreditInventoryRepository inventoryRepository,
        CreditLimitService limitService
    ) {
        this.accountService = accountService;
        this.inventoryRepository = inventoryRepository;
        this.limitService = limitService;
    }
    
    public boolean processPledge(String custodianId, String userId, String assetId, BigDecimal amount) {
        // Check if pledge is within limits
        if (!limitService.checkLimit(custodianId, assetId, amount)) {
            logger.warn("Pledge exceeds limit: {} {} {}", custodianId, assetId, amount);
            return false;
        }
        
        try {
            // Record in credit inventory
            CreditInventory inventory = new CreditInventory();
            inventory.setCustodianId(custodianId);
            inventory.setUserId(userId);
            inventory.setAssetId(assetId);
            inventory.setAmount(amount);
            inventory.setTimestamp(new Date());
            
            inventoryRepository.save(inventory);
            
            // Credit user account
            accountService.creditAccount(userId, assetId, amount);
            
            logger.info("Processed pledge: {} {} {} {}", custodianId, userId, assetId, amount);
            return true;
        } catch (Exception e) {
            logger.error("Error processing pledge", e);
            return false;
        }
    }
}
```

### Step 4: Implement Account Integration

Integrate with the exchange's account system to credit and debit user accounts:

```mermaid
flowchart TD
    CREDIT[Credit Manager] -->|"Credit Request"| ACCOUNT[Account Service]
    ACCOUNT -->|"Update"| DB[Account Database]
    ACCOUNT -->|"Notify"| TRADING[Trading System]
```

*Figure 4: Account integration workflow*

#### Java Implementation Example

```java
// Account Service integration
public class AccountService {
    private final AccountRepository accountRepository;
    private final LedgerService ledgerService;
    private final EventPublisher eventPublisher;
    
    @Transactional
    public void creditAccount(String userId, String assetId, BigDecimal amount) {
        // Get or create account
        Account account = accountRepository.findByUserIdAndAssetId(userId, assetId)
            .orElseGet(() -> {
                Account newAccount = new Account();
                newAccount.setUserId(userId);
                newAccount.setAssetId(assetId);
                newAccount.setBalance(BigDecimal.ZERO);
                return accountRepository.save(newAccount);
            });
        
        // Update balance
        account.setBalance(account.getBalance().add(amount));
        accountRepository.save(account);
        
        // Record in ledger
        LedgerEntry entry = new LedgerEntry();
        entry.setUserId(userId);
        entry.setAssetId(assetId);
        entry.setAmount(amount);
        entry.setType(LedgerEntryType.CREDIT);
        entry.setSource("PLEDGE");
        entry.setTimestamp(new Date());
        ledgerService.recordEntry(entry);
        
        // Publish event
        eventPublisher.publishBalanceChange(userId, assetId, amount);
    }
}
```

### Step 5: Implement Settlement Process

The settlement process reconciles trading activity at the end of the day:

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    
    Exchange->>Exchange: Generate settlement report
    Exchange->>Redis: Publish settlement report
    Redis->>WSP: Forward settlement report
    
    WSP->>Exchange: Transfer BOUGHT assets
    Exchange->>Exchange: Update funding balances
    
    WSP->>Exchange: Deposit SOLD assets
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark entries as settled
    
    Exchange->>Redis: Publish settlement completion
    Redis->>WSP: Forward settlement completion
```

*Figure 5: Settlement process sequence*

#### Java Implementation Example

```java
// Settlement Service implementation
public class SettlementService {
    private final AccountService accountService;
    private final CreditManager creditManager;
    private final LedgerService ledgerService;
    private final RedisAdapter redisAdapter;
    
    public void generateSettlementReport(String custodianId, Date settlementDate) {
        // Get all unsettled ledger entries for the custodian
        List<LedgerEntry> entries = ledgerService.findUnsettledEntriesByCustodianAndDate(
            custodianId, settlementDate
        );
        
        // Group by user and asset
        Map<String, Map<String, BigDecimal>> netPositions = new HashMap<>();
        
        for (LedgerEntry entry : entries) {
            String userId = entry.getUserId();
            String assetId = entry.getAssetId();
            BigDecimal amount = entry.getAmount();
            
            netPositions
                .computeIfAbsent(userId, k -> new HashMap<>())
                .merge(assetId, amount, BigDecimal::add);
        }
        
        // Create settlement report
        SettlementReport report = new SettlementReport();
        report.setCustodianId(custodianId);
        report.setSettlementDate(settlementDate);
        report.setPositions(netPositions);
        
        // Publish settlement report
        String reportJson = new ObjectMapper().writeValueAsString(report);
        redisAdapter.publishSettlementReport(custodianId, reportJson);
    }
}
```

### Step 6: Implement Reconciliation Engine

The reconciliation engine verifies that all settlements are complete:

```mermaid
flowchart TD
    SETTLEMENT[Settlement Service] -->|"Settlement Data"| RECONCILIATION[Reconciliation Engine]
    RECONCILIATION -->|"Query"| INVENTORY[Credit Inventory]
    RECONCILIATION -->|"Query"| LEDGER[Ledger Entries]
    RECONCILIATION -->|"Verify"| CHECK{[assets - credits] >= 0}
    CHECK -->|"Yes"| COMPLETE[Mark Complete]
    CHECK -->|"No"| ALERT[Generate Alert]
```

*Figure 6: Reconciliation engine workflow*

## Testing and Validation

### Unit Testing

Create comprehensive unit tests for each component:

```java
// Credit Manager unit test example
@Test
public void testProcessPledge_Success() {
    // Arrange
    String custodianId = "custodian1";
    String userId = "user1";
    String assetId = "BTC";
    BigDecimal amount = new BigDecimal("1.0");
    
    when(limitService.checkLimit(custodianId, assetId, amount)).thenReturn(true);
    
    // Act
    boolean result = creditManager.processPledge(custodianId, userId, assetId, amount);
    
    // Assert
    assertTrue(result);
    verify(inventoryRepository).save(any(CreditInventory.class));
    verify(accountService).creditAccount(userId, assetId, amount);
}
```

### Integration Testing

Test the integration between components:

```java
// Redis Adapter integration test example
@Test
public void testRedisAdapterIntegration() {
    // Arrange
    String custodianId = "custodian1";
    String userId = "user1";
    String assetId = "BTC";
    BigDecimal amount = new BigDecimal("1.0");
    
    String pledgeMessage = String.format(
        "{\"custodianId\":\"%s\",\"userId\":\"%s\",\"assetId\":\"%s\",\"amount\":\"%s\"}",
        custodianId, userId, assetId, amount
    );
    
    // Act
    redisTemplate.convertAndSend("custodian:custodian1:pledge", pledgeMessage);
    
    // Assert (with appropriate waiting/polling)
    await().atMost(5, TimeUnit.SECONDS).until(() -> {
        Optional<Account> account = accountRepository.findByUserIdAndAssetId(userId, assetId);
        return account.isPresent() && account.get().getBalance().compareTo(amount) == 0;
    });
}
```

## Operational Considerations

### Monitoring

Implement comprehensive monitoring for the Redis Mirror integration:

1. **Key Metrics to Monitor**:
   - Pledge request rate and success/failure ratio
   - Settlement request rate and success/failure ratio
   - Credit inventory levels
   - Redis connection pool utilization
   - Event processing latency

2. **Alerting**:
   - Settlement reconciliation failures
   - High pledge rejection rates
   - Redis connection issues
   - Event processing delays

### Error Handling

Implement robust error handling:

1. **Retry Mechanisms**:
   - Implement exponential backoff for Redis connection issues
   - Use circuit breakers for persistent failures
   - Queue failed operations for retry

2. **Logging**:
   - Log all Redis Mirror events with appropriate context
   - Include correlation IDs for tracing
   - Log performance metrics for monitoring

### Security Considerations

Ensure secure implementation:

1. **Authentication**:
   - Use strong Redis authentication
   - Implement proper credential management
   - Rotate credentials regularly

2. **Data Protection**:
   - Encrypt sensitive data in transit
   - Implement proper access controls
   - Audit all credit operations

## Implementation Checklist

Use this checklist to ensure a complete implementation:

- [ ] Set up Redis client with proper connection pooling
- [ ] Implement Redis Adapter for event subscription and publication
- [ ] Implement Credit Manager for pledge processing
- [ ] Integrate with Account System for balance updates
- [ ] Implement Settlement Service for end-of-day reconciliation
- [ ] Implement Reconciliation Engine for settlement verification
- [ ] Set up comprehensive monitoring and alerting
- [ ] Implement robust error handling and retry mechanisms
- [ ] Conduct thorough testing (unit, integration, end-to-end)
- [ ] Document integration points and operational procedures

## Troubleshooting

### Common Issues

1. **Redis Connection Issues**:
   - Check network connectivity
   - Verify Redis credentials
   - Ensure proper connection pool configuration

2. **Event Processing Failures**:
   - Check event format and schema
   - Verify handler implementation
   - Check for database connectivity issues

3. **Settlement Reconciliation Failures**:
   - Verify credit inventory records
   - Check ledger entries for accuracy
   - Ensure proper settlement timing

## Summary

Integrating an exchange with Redis Mirror involves several key components:
- Redis client for communication
- Redis Adapter for event handling
- Credit Manager for pledge processing
- Account integration for balance updates
- Settlement Service for end-of-day reconciliation
- Reconciliation Engine for verification

By following this guide, exchanges can implement a robust integration with the Redis Mirror standard, enabling off-exchange trading capabilities for their users.

---

**Next:**
- [WSP Integration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-WSP-Integration) - Step-by-step integration guide for WSPs
