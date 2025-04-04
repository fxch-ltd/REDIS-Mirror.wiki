# WSP Integration Guide for Redis Mirror

This document provides a comprehensive step-by-step guide for Wallet Service Providers (WSPs) to integrate with the Redis Mirror standard. It covers implementation details, code patterns, testing procedures, and operational considerations.

## Integration Overview

Integrating a WSP with Redis Mirror involves several key components:

```mermaid
flowchart TD
    subgraph "WSP Systems"
        UI[User Interface]
        VAULT[Vault Management]
        ASSET[Asset Management]
        SETTLEMENT[Settlement System]
    end
    
    subgraph "Redis Mirror Components"
        ADAPTER[Redis Adapter]
        PLEDGE[Pledge Manager]
        SETTLEMENT_MGR[Settlement Manager]
    end
    
    UI -->|"Pledge Requests"| PLEDGE
    PLEDGE -->|"Vault Operations"| VAULT
    PLEDGE -->|"Publish Events"| ADAPTER
    ADAPTER -->|"Exchange Responses"| PLEDGE
    SETTLEMENT -->|"Settlement Operations"| SETTLEMENT_MGR
    SETTLEMENT_MGR -->|"Asset Transfers"| ASSET
    SETTLEMENT_MGR -->|"Publish Events"| ADAPTER
```

*Figure 1: WSP integration components*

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
    PROC -->|"Actions"| WSP[WSP Systems]
    WSP -->|"Responses"| PROC
    PROC -->|"Publish"| PUB
    PUB -->|"Events"| REDIS
```

*Figure 2: Redis Adapter architecture*

#### Java Implementation Example

```java
// Redis Adapter implementation
public class RedisAdapter {
    private final RedisMirrorClient redisClient;
    private final PledgeManager pledgeManager;
    private final SettlementManager settlementManager;
    private final ExecutorService executorService;
    
    public RedisAdapter(
        RedisMirrorClient redisClient,
        PledgeManager pledgeManager,
        SettlementManager settlementManager
    ) {
        this.redisClient = redisClient;
        this.pledgeManager = pledgeManager;
        this.settlementManager = settlementManager;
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
            }, "exchange:*:pledge_response", "exchange:*:settlement_report");
        }
    }
    
    private void processEvent(String channel, String message) {
        try {
            JsonNode eventData = new ObjectMapper().readTree(message);
            
            if (channel.contains(":pledge_response")) {
                processPledgeResponse(eventData);
            } else if (channel.contains(":settlement_report")) {
                processSettlementReport(eventData);
            }
        } catch (Exception e) {
            logger.error("Error processing event", e);
        }
    }
    
    private void processPledgeResponse(JsonNode eventData) {
        String custodianId = eventData.get("custodianId").asText();
        String userId = eventData.get("userId").asText();
        boolean success = eventData.get("success").asBoolean();
        
        // Process pledge response
        pledgeManager.handlePledgeResponse(custodianId, userId, success);
    }
    
    public void publishPledgeRequest(String custodianId, String userId, String assetId, BigDecimal amount) {
        try (Jedis jedis = redisClient.getConnection()) {
            String request = new ObjectMapper().writeValueAsString(Map.of(
                "custodianId", custodianId,
                "userId", userId,
                "assetId", assetId,
                "amount", amount.toString(),
                "timestamp", System.currentTimeMillis()
            ));
            
            jedis.publish("custodian:" + custodianId + ":" + userId + ":pledge", request);
        } catch (Exception e) {
            logger.error("Error publishing pledge request", e);
        }
    }
}
```

### Step 3: Implement Pledge Manager

The Pledge Manager handles user pledge requests and vault operations:

```mermaid
flowchart TD
    UI[User Interface] -->|"Pledge Request"| PLEDGE[Pledge Manager]
    PLEDGE -->|"Validate"| USER[User Permissions]
    PLEDGE -->|"Lock Assets"| VAULT[Vault Manager]
    PLEDGE -->|"Publish Request"| ADAPTER[Redis Adapter]
    ADAPTER -->|"Exchange Response"| PLEDGE
    PLEDGE -->|"Update Status"| UI
```

*Figure 3: Pledge Manager workflow*

#### Java Implementation Example

```java
// Pledge Manager implementation
public class PledgeManager {
    private final VaultManager vaultManager;
    private final UserPermissionService permissionService;
    private final RedisAdapter redisAdapter;
    private final PledgeRepository pledgeRepository;
    
    public PledgeManager(
        VaultManager vaultManager,
        UserPermissionService permissionService,
        RedisAdapter redisAdapter,
        PledgeRepository pledgeRepository
    ) {
        this.vaultManager = vaultManager;
        this.permissionService = permissionService;
        this.redisAdapter = redisAdapter;
        this.pledgeRepository = pledgeRepository;
    }
    
    public PledgeResult processPledgeRequest(String userId, String assetId, BigDecimal amount) {
        // Check user permissions
        if (!permissionService.canPledge(userId, assetId, amount)) {
            logger.warn("User {} not permitted to pledge {} {}", userId, amount, assetId);
            return PledgeResult.failure("Insufficient permissions");
        }
        
        try {
            // Get custodian ID for this WSP
            String custodianId = getCustodianId();
            
            // Lock assets in vault
            boolean locked = vaultManager.lockAssets(userId, assetId, amount);
            
            if (!locked) {
                logger.warn("Failed to lock assets for user {} {} {}", userId, amount, assetId);
                return PledgeResult.failure("Failed to lock assets");
            }
            
            // Create pledge record
            Pledge pledge = new Pledge();
            pledge.setUserId(userId);
            pledge.setAssetId(assetId);
            pledge.setAmount(amount);
            pledge.setStatus(PledgeStatus.PENDING);
            pledge.setTimestamp(new Date());
            
            pledgeRepository.save(pledge);
            
            // Publish pledge request
            redisAdapter.publishPledgeRequest(custodianId, userId, assetId, amount);
            
            logger.info("Processed pledge request: {} {} {}", userId, amount, assetId);
            return PledgeResult.pending(pledge.getId());
        } catch (Exception e) {
            logger.error("Error processing pledge request", e);
            return PledgeResult.failure("Internal error");
        }
    }
    
    public void handlePledgeResponse(String custodianId, String userId, boolean success) {
        try {
            // Find pending pledge
            List<Pledge> pendingPledges = pledgeRepository.findByUserIdAndStatus(
                userId, PledgeStatus.PENDING
            );
            
            if (pendingPledges.isEmpty()) {
                logger.warn("No pending pledge found for user {}", userId);
                return;
            }
            
            Pledge pledge = pendingPledges.get(0);
            
            if (success) {
                // Update pledge status
                pledge.setStatus(PledgeStatus.CONFIRMED);
                pledgeRepository.save(pledge);
                
                logger.info("Pledge confirmed: {} {} {}", userId, pledge.getAmount(), pledge.getAssetId());
            } else {
                // Unlock assets
                vaultManager.unlockAssets(userId, pledge.getAssetId(), pledge.getAmount());
                
                // Update pledge status
                pledge.setStatus(PledgeStatus.REJECTED);
                pledgeRepository.save(pledge);
                
                logger.warn("Pledge rejected: {} {} {}", userId, pledge.getAmount(), pledge.getAssetId());
            }
        } catch (Exception e) {
            logger.error("Error handling pledge response", e);
        }
    }
}
```

### Step 4: Implement Vault Manager

The Vault Manager handles secure storage of assets in dedicated pledge vaults:

```mermaid
flowchart TD
    PLEDGE[Pledge Manager] -->|"Lock Assets"| VAULT[Vault Manager]
    VAULT -->|"Create/Use"| PLEDGE_VAULT[Pledge Vault]
    VAULT -->|"Transfer"| USER_WALLET[User Wallet]
    VAULT -->|"Apply"| POLICY[Lobster Basket Policy]
```

*Figure 4: Vault Manager workflow*

#### Java Implementation Example

```java
// Vault Manager implementation
public class VaultManager {
    private final WalletService walletService;
    private final VaultRepository vaultRepository;
    private final PolicyService policyService;
    
    public VaultManager(
        WalletService walletService,
        VaultRepository vaultRepository,
        PolicyService policyService
    ) {
        this.walletService = walletService;
        this.vaultRepository = vaultRepository;
        this.policyService = policyService;
    }
    
    public boolean lockAssets(String userId, String assetId, BigDecimal amount) {
        try {
            // Get or create pledge vault
            Vault pledgeVault = getOrCreatePledgeVault(userId);
            
            // Check if user has sufficient balance
            BigDecimal userBalance = walletService.getBalance(userId, assetId);
            
            if (userBalance.compareTo(amount) < 0) {
                logger.warn("Insufficient balance: {} {} {}", userId, amount, assetId);
                return false;
            }
            
            // Transfer assets to pledge vault
            boolean transferred = walletService.transfer(
                userId, pledgeVault.getId(), assetId, amount
            );
            
            if (!transferred) {
                logger.warn("Failed to transfer assets to pledge vault: {} {} {}", 
                    userId, amount, assetId);
                return false;
            }
            
            // Apply lobster basket policy
            policyService.applyLobsterBasketPolicy(pledgeVault.getId());
            
            logger.info("Locked assets in pledge vault: {} {} {}", userId, amount, assetId);
            return true;
        } catch (Exception e) {
            logger.error("Error locking assets", e);
            return false;
        }
    }
}
```

### Step 5: Implement Settlement Manager

The Settlement Manager handles the settlement process at the end of the day:

```mermaid
sequenceDiagram
    participant Exchange
    participant Redis
    participant WSP
    participant User
    
    Exchange->>Redis: Publish settlement report
    Redis->>WSP: Forward settlement report
    WSP->>User: Notify settlement initiated
    
    WSP->>Exchange: Transfer BOUGHT assets to funding
    Exchange->>Exchange: Update funding balances
    WSP->>User: Withdraw BOUGHT assets to exit address
    
    WSP->>Exchange: Deposit SOLD assets to funding
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark entries as settled
    
    Exchange->>Redis: Publish settlement completion
    Redis->>WSP: Forward settlement completion
    WSP->>User: Notify settlement completed
```

*Figure 5: Settlement process sequence*

#### Java Implementation Example

```java
// Settlement Manager implementation
public class SettlementManager {
    private final VaultManager vaultManager;
    private final ExchangeService exchangeService;
    private final UserNotificationService notificationService;
    private final SettlementRepository settlementRepository;
    
    public void processSettlementReport(SettlementReport report) {
        try {
            // Create settlement record
            Settlement settlement = new Settlement();
            settlement.setCustodianId(report.getCustodianId());
            settlement.setSettlementDate(report.getSettlementDate());
            settlement.setStatus(SettlementStatus.INITIATED);
            
            settlementRepository.save(settlement);
            
            // Process each user's positions
            for (Map.Entry<String, Map<String, BigDecimal>> userEntry : report.getPositions().entrySet()) {
                String userId = userEntry.getKey();
                Map<String, BigDecimal> positions = userEntry.getValue();
                
                // Notify user
                notificationService.notifySettlementInitiated(userId, positions);
                
                // Process bought and sold assets
                processUserSettlement(userId, positions);
            }
            
            // Update settlement status
            settlement.setStatus(SettlementStatus.COMPLETED);
            settlementRepository.save(settlement);
            
            logger.info("Settlement completed: {}", report.getCustodianId());
        } catch (Exception e) {
            logger.error("Error processing settlement report", e);
        }
    }
    
    private void processUserSettlement(String userId, Map<String, BigDecimal> positions) {
        // Implementation details for processing user settlement
    }
}
```

## Testing and Validation

### Unit Testing

Create comprehensive unit tests for each component:

```java
// Pledge Manager unit test example
@Test
public void testProcessPledgeRequest_Success() {
    // Arrange
    String userId = "user1";
    String assetId = "BTC";
    BigDecimal amount = new BigDecimal("1.0");
    
    when(permissionService.canPledge(userId, assetId, amount)).thenReturn(true);
    when(vaultManager.lockAssets(userId, assetId, amount)).thenReturn(true);
    
    // Act
    PledgeResult result = pledgeManager.processPledgeRequest(userId, assetId, amount);
    
    // Assert
    assertTrue(result.isSuccess());
    assertEquals(PledgeStatus.PENDING, result.getStatus());
    verify(pledgeRepository).save(any(Pledge.class));
    verify(redisAdapter).publishPledgeRequest(anyString(), eq(userId), eq(assetId), eq(amount));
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
    boolean success = true;
    
    String responseMessage = String.format(
        "{\"custodianId\":\"%s\",\"userId\":\"%s\",\"eventType\":\"pledge_response\",\"success\":%s,\"timestamp\":%d}",
        custodianId, userId, success, System.currentTimeMillis()
    );
    
    // Act
    redisTemplate.convertAndSend("exchange:" + custodianId + ":pledge_response", responseMessage);
    
    // Assert (with appropriate waiting/polling)
    await().atMost(5, TimeUnit.SECONDS).until(() -> {
        Optional<Pledge> pledge = pledgeRepository.findByUserIdAndStatus(userId, PledgeStatus.CONFIRMED);
        return pledge.isPresent();
    });
}
```

## Operational Considerations

### Monitoring

Implement comprehensive monitoring for the Redis Mirror integration:

1. **Key Metrics to Monitor**:
   - Pledge request rate and success/failure ratio
   - Vault operation success/failure ratio
   - Settlement process status
   - Redis connection pool utilization
   - Event processing latency

2. **Alerting**:
   - Settlement failures
   - High pledge rejection rates
   - Redis connection issues
   - Vault operation failures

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

1. **Vault Security**:
   - Implement "lobster basket" policy for pledge vaults
   - Ensure proper access controls for vault operations
   - Implement multi-signature requirements for high-value operations

2. **Data Protection**:
   - Encrypt sensitive data in transit
   - Implement proper access controls
   - Audit all pledge and settlement operations

## Implementation Checklist

Use this checklist to ensure a complete implementation:

- [ ] Set up Redis client with proper connection pooling
- [ ] Implement Redis Adapter for event subscription and publication
- [ ] Implement Pledge Manager for user pledge requests
- [ ] Implement Vault Manager for secure asset storage
- [ ] Implement Settlement Manager for end-of-day settlement
- [ ] Implement User Interface for pledge management
- [ ] Set up comprehensive monitoring and alerting
- [ ] Implement robust error handling and retry mechanisms
- [ ] Conduct thorough testing (unit, integration, end-to-end)
- [ ] Document integration points and operational procedures

## Summary

Integrating a WSP with Redis Mirror involves several key components:
- Redis client for communication
- Redis Adapter for event handling
- Pledge Manager for user pledge requests
- Vault Manager for secure asset storage
- Settlement Manager for end-of-day settlement

By following this guide, WSPs can implement a robust integration with the Redis Mirror standard, enabling off-exchange trading capabilities for their users.

---

**Next:**
- [Architecture](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Architecture) - Learn about the overall system architecture
- [Redis Configuration](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Integration-Redis-Configuration) - Learn about Redis setup requirements
