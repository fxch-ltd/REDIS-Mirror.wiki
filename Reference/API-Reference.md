# Redis Mirror API Reference

This document provides a comprehensive reference for the Redis Mirror API. It covers the various endpoints, request/response formats, and authentication mechanisms used in the Redis Mirror system.

## API Overview

Redis Mirror provides several APIs for different components of the system:

1. **Redis Pub/Sub API**: Used for real-time communication between WSPs and exchanges
2. **Redis Stream API**: Used for event sourcing and processing
3. **REST API**: Used for administrative and reporting functions
4. **WebSocket API**: Used for real-time updates to user interfaces

```mermaid
flowchart TD
    CLIENT[Client Application] -->|"Interact With"| API[Redis Mirror API]
    
    API -->|"Type"| PUBSUB[Redis Pub/Sub API]
    API -->|"Type"| STREAM[Redis Stream API]
    API -->|"Type"| REST[REST API]
    API -->|"Type"| WS[WebSocket API]
    
    PUBSUB -->|"Used For"| REALTIME[Real-time Communication]
    STREAM -->|"Used For"| EVENTS[Event Sourcing]
    REST -->|"Used For"| ADMIN[Administration]
    WS -->|"Used For"| UPDATES[Real-time Updates]
```

*Figure 1: API overview*

## Redis Pub/Sub API

The Redis Pub/Sub API is the primary mechanism for real-time communication between WSPs and exchanges in the Redis Mirror system.

### Channel Structure

Redis Pub/Sub channels follow a standardized naming convention:

```
{entity}:{id}:{event}
```

Where:
- `{entity}` is the type of entity (e.g., custodian, exchange)
- `{id}` is the unique identifier for the entity
- `{event}` is the type of event (e.g., pledge, credit, settlement)

### Common Channels

| Channel | Description | Publisher | Subscriber |
|---------|-------------|-----------|------------|
| `custodian:{id}:pledge` | Pledge requests | WSP | Exchange |
| `custodian:{id}:unpledge` | Unpledge requests | WSP | Exchange |
| `exchange:{id}:pledge_response` | Pledge responses | Exchange | WSP |
| `exchange:{id}:unpledge_response` | Unpledge responses | Exchange | WSP |
| `exchange:{id}:settlement` | Settlement reports | Exchange | WSP |
| `custodian:{id}:settlement_response` | Settlement responses | WSP | Exchange |

### Message Format

Messages published to Redis Pub/Sub channels are JSON-encoded strings with the following structure:

```json
{
  "id": "unique-message-id",
  "type": "event-type",
  "timestamp": 1680566400,
  "data": {
    // Event-specific data
  }
}
```

### Pledge Request

**Channel**: `custodian:{id}:pledge`

**Message Format**:

```json
{
  "id": "pledge-123",
  "type": "pledge_request",
  "timestamp": 1680566400,
  "data": {
    "userId": "user-456",
    "assetId": "BTC",
    "amount": "1.5",
    "requestId": "req-789"
  }
}
```

### Pledge Response

**Channel**: `exchange:{id}:pledge_response`

**Message Format**:

```json
{
  "id": "response-123",
  "type": "pledge_response",
  "timestamp": 1680566410,
  "data": {
    "userId": "user-456",
    "assetId": "BTC",
    "amount": "1.5",
    "requestId": "req-789",
    "status": "accepted",
    "reason": null
  }
}
```

### Settlement Report

**Channel**: `exchange:{id}:settlement`

**Message Format**:

```json
{
  "id": "settlement-123",
  "type": "settlement_report",
  "timestamp": 1680566420,
  "data": {
    "settlementDate": "2023-04-04",
    "positions": {
      "user-456": {
        "BTC": "-1.0",
        "ETH": "10.0",
        "USDT": "50000.0"
      }
    }
  }
}
```

### Implementation Example

#### Publishing a Message

```java
// Java example of publishing a message
public void publishPledgeRequest(String custodianId, PledgeRequest request) {
    try (Jedis jedis = jedisPool.getResource()) {
        String channel = "custodian:" + custodianId + ":pledge";
        
        Map<String, Object> message = new HashMap<>();
        message.put("id", UUID.randomUUID().toString());
        message.put("type", "pledge_request");
        message.put("timestamp", System.currentTimeMillis() / 1000);
        message.put("data", request);
        
        String messageJson = objectMapper.writeValueAsString(message);
        jedis.publish(channel, messageJson);
    } catch (Exception e) {
        logger.error("Error publishing pledge request", e);
        throw new RuntimeException("Error publishing pledge request", e);
    }
}
```

#### Subscribing to Messages

```java
// Java example of subscribing to messages
public void subscribeToPledgeResponses(String exchangeId, Consumer<PledgeResponse> handler) {
    Thread subscriptionThread = new Thread(() -> {
        try (Jedis jedis = jedisPool.getResource()) {
            String channel = "exchange:" + exchangeId + ":pledge_response";
            
            jedis.subscribe(new JedisPubSub() {
                @Override
                public void onMessage(String channel, String message) {
                    try {
                        JsonNode messageNode = objectMapper.readTree(message);
                        String type = messageNode.get("type").asText();
                        
                        if ("pledge_response".equals(type)) {
                            PledgeResponse response = objectMapper.treeToValue(
                                messageNode.get("data"), PledgeResponse.class);
                            handler.accept(response);
                        }
                    } catch (Exception e) {
                        logger.error("Error processing pledge response", e);
                    }
                }
            }, channel);
        } catch (Exception e) {
            logger.error("Error subscribing to pledge responses", e);
        }
    });
    
    subscriptionThread.setDaemon(true);
    subscriptionThread.start();
}
```

## Redis Stream API

The Redis Stream API is used for event sourcing and processing in the Redis Mirror system.

### Stream Structure

Redis Streams follow a standardized naming convention:

```
{entity}:{id}:stream
```

Where:
- `{entity}` is the type of entity (e.g., custodian, exchange)
- `{id}` is the unique identifier for the entity

### Common Streams

| Stream | Description | Producer | Consumer |
|--------|-------------|----------|----------|
| `custodian:{id}:stream` | Custodian events | WSP | Exchange, WSP |
| `exchange:{id}:stream` | Exchange events | Exchange | WSP, Exchange |
| `settlement` | Settlement events | Exchange, WSP | Exchange, WSP |

### Event Format

Events added to Redis Streams have the following field structure:

```
type {event-type} timestamp {timestamp} data {json-data}
```

### Pledge Event

**Stream**: `custodian:{id}:stream`

**Event Fields**:

```
type pledge_request timestamp 1680566400 data {"userId":"user-456","assetId":"BTC","amount":"1.5","requestId":"req-789"}
```

### Credit Event

**Stream**: `exchange:{id}:stream`

**Event Fields**:

```
type credit_issued timestamp 1680566410 data {"userId":"user-456","assetId":"BTC","amount":"1.5","requestId":"req-789"}
```

### Settlement Event

**Stream**: `settlement`

**Event Fields**:

```
type settlement_initiated timestamp 1680566420 data {"settlementDate":"2023-04-04","exchangeId":"exchange-123","custodianId":"custodian-456"}
```

### Implementation Example

#### Adding an Event

```java
// Java example of adding an event to a stream
public void addPledgeEvent(String custodianId, PledgeRequest request) {
    try (Jedis jedis = jedisPool.getResource()) {
        String stream = "custodian:" + custodianId + ":stream";
        
        Map<String, String> fields = new HashMap<>();
        fields.put("type", "pledge_request");
        fields.put("timestamp", String.valueOf(System.currentTimeMillis() / 1000));
        fields.put("data", objectMapper.writeValueAsString(request));
        
        jedis.xadd(stream, StreamEntryID.NEW_ENTRY, fields);
    } catch (Exception e) {
        logger.error("Error adding pledge event", e);
        throw new RuntimeException("Error adding pledge event", e);
    }
}
```

#### Consuming Events

```java
// Java example of consuming events from a stream
public void consumeExchangeEvents(String exchangeId, Consumer<Map<String, String>> handler) {
    Thread consumerThread = new Thread(() -> {
        try (Jedis jedis = jedisPool.getResource()) {
            String stream = "exchange:" + exchangeId + ":stream";
            String group = "wsp-consumer-group";
            String consumer = "wsp-consumer-" + UUID.randomUUID().toString();
            
            // Create consumer group if it doesn't exist
            try {
                jedis.xgroupCreate(stream, group, StreamEntryID.LAST_ENTRY, true);
            } catch (JedisDataException e) {
                // Group already exists, ignore
            }
            
            while (true) {
                List<Map.Entry<String, List<StreamEntry>>> entries = jedis.xreadGroup(
                    group, consumer, 1, 0, false, Map.of(stream, StreamEntryID.UNRECEIVED_ENTRY));
                
                for (Map.Entry<String, List<StreamEntry>> entry : entries) {
                    for (StreamEntry streamEntry : entry.getValue()) {
                        handler.accept(streamEntry.getFields());
                        jedis.xack(stream, group, streamEntry.getID());
                    }
                }
            }
        } catch (Exception e) {
            logger.error("Error consuming exchange events", e);
        }
    });
    
    consumerThread.setDaemon(true);
    consumerThread.start();
}
```

## REST API

The REST API is used for administrative and reporting functions in the Redis Mirror system.

### Base URL

The base URL for the REST API is:

```
https://{host}/api/v1
```

### Authentication

The REST API uses JWT (JSON Web Token) authentication. To authenticate, include the JWT token in the `Authorization` header:

```
Authorization: Bearer {token}
```

### Endpoints

#### Authentication

##### Login

**Endpoint**: `POST /auth/login`

**Request Body**:

```json
{
  "username": "admin",
  "password": "password"
}
```

**Response Body**:

```json
{
  "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "expiresIn": 3600
}
```

#### Custodian Management

##### List Custodians

**Endpoint**: `GET /custodians`

**Response Body**:

```json
{
  "custodians": [
    {
      "id": "custodian-123",
      "name": "Acme Custodian",
      "status": "active"
    },
    {
      "id": "custodian-456",
      "name": "Beta Custodian",
      "status": "active"
    }
  ]
}
```

##### Get Custodian

**Endpoint**: `GET /custodians/{id}`

**Response Body**:

```json
{
  "id": "custodian-123",
  "name": "Acme Custodian",
  "status": "active",
  "createdAt": "2023-01-01T00:00:00Z",
  "updatedAt": "2023-04-01T00:00:00Z"
}
```

##### Create Custodian

**Endpoint**: `POST /custodians`

**Request Body**:

```json
{
  "name": "New Custodian",
  "status": "active"
}
```

**Response Body**:

```json
{
  "id": "custodian-789",
  "name": "New Custodian",
  "status": "active",
  "createdAt": "2023-04-04T12:00:00Z",
  "updatedAt": "2023-04-04T12:00:00Z"
}
```

#### Exchange Management

##### List Exchanges

**Endpoint**: `GET /exchanges`

**Response Body**:

```json
{
  "exchanges": [
    {
      "id": "exchange-123",
      "name": "Alpha Exchange",
      "status": "active"
    },
    {
      "id": "exchange-456",
      "name": "Beta Exchange",
      "status": "active"
    }
  ]
}
```

##### Get Exchange

**Endpoint**: `GET /exchanges/{id}`

**Response Body**:

```json
{
  "id": "exchange-123",
  "name": "Alpha Exchange",
  "status": "active",
  "createdAt": "2023-01-01T00:00:00Z",
  "updatedAt": "2023-04-01T00:00:00Z"
}
```

##### Create Exchange

**Endpoint**: `POST /exchanges`

**Request Body**:

```json
{
  "name": "New Exchange",
  "status": "active"
}
```

**Response Body**:

```json
{
  "id": "exchange-789",
  "name": "New Exchange",
  "status": "active",
  "createdAt": "2023-04-04T12:00:00Z",
  "updatedAt": "2023-04-04T12:00:00Z"
}
```

#### Pledge Management

##### List Pledges

**Endpoint**: `GET /pledges`

**Query Parameters**:
- `custodianId` (optional): Filter by custodian ID
- `userId` (optional): Filter by user ID
- `assetId` (optional): Filter by asset ID
- `status` (optional): Filter by status
- `page` (optional): Page number (default: 1)
- `limit` (optional): Page size (default: 10)

**Response Body**:

```json
{
  "pledges": [
    {
      "id": "pledge-123",
      "userId": "user-456",
      "custodianId": "custodian-789",
      "assetId": "BTC",
      "amount": "1.5",
      "status": "confirmed",
      "createdAt": "2023-04-04T10:00:00Z",
      "updatedAt": "2023-04-04T10:01:00Z"
    }
  ],
  "pagination": {
    "page": 1,
    "limit": 10,
    "total": 1
  }
}
```

##### Get Pledge

**Endpoint**: `GET /pledges/{id}`

**Response Body**:

```json
{
  "id": "pledge-123",
  "userId": "user-456",
  "custodianId": "custodian-789",
  "assetId": "BTC",
  "amount": "1.5",
  "status": "confirmed",
  "createdAt": "2023-04-04T10:00:00Z",
  "updatedAt": "2023-04-04T10:01:00Z"
}
```

#### Settlement Management

##### List Settlements

**Endpoint**: `GET /settlements`

**Query Parameters**:
- `custodianId` (optional): Filter by custodian ID
- `exchangeId` (optional): Filter by exchange ID
- `settlementDate` (optional): Filter by settlement date
- `status` (optional): Filter by status
- `page` (optional): Page number (default: 1)
- `limit` (optional): Page size (default: 10)

**Response Body**:

```json
{
  "settlements": [
    {
      "id": "settlement-123",
      "custodianId": "custodian-456",
      "exchangeId": "exchange-789",
      "settlementDate": "2023-04-04",
      "status": "completed",
      "createdAt": "2023-04-04T17:00:00Z",
      "updatedAt": "2023-04-04T19:00:00Z"
    }
  ],
  "pagination": {
    "page": 1,
    "limit": 10,
    "total": 1
  }
}
```

##### Get Settlement

**Endpoint**: `GET /settlements/{id}`

**Response Body**:

```json
{
  "id": "settlement-123",
  "custodianId": "custodian-456",
  "exchangeId": "exchange-789",
  "settlementDate": "2023-04-04",
  "status": "completed",
  "positions": {
    "user-123": {
      "BTC": "-1.0",
      "ETH": "10.0",
      "USDT": "50000.0"
    }
  },
  "createdAt": "2023-04-04T17:00:00Z",
  "updatedAt": "2023-04-04T19:00:00Z"
}
```

#### Reporting

##### Get Pledge Report

**Endpoint**: `GET /reports/pledges`

**Query Parameters**:
- `custodianId` (optional): Filter by custodian ID
- `exchangeId` (optional): Filter by exchange ID
- `startDate` (optional): Filter by start date
- `endDate` (optional): Filter by end date
- `format` (optional): Report format (json, csv, pdf)

**Response Body (JSON)**:

```json
{
  "report": {
    "startDate": "2023-04-01",
    "endDate": "2023-04-04",
    "custodianId": "custodian-456",
    "exchangeId": "exchange-789",
    "pledges": [
      {
        "id": "pledge-123",
        "userId": "user-456",
        "assetId": "BTC",
        "amount": "1.5",
        "status": "confirmed",
        "createdAt": "2023-04-04T10:00:00Z"
      }
    ],
    "summary": {
      "totalPledges": 1,
      "totalAmount": {
        "BTC": "1.5"
      }
    }
  }
}
```

##### Get Settlement Report

**Endpoint**: `GET /reports/settlements`

**Query Parameters**:
- `custodianId` (optional): Filter by custodian ID
- `exchangeId` (optional): Filter by exchange ID
- `startDate` (optional): Filter by start date
- `endDate` (optional): Filter by end date
- `format` (optional): Report format (json, csv, pdf)

**Response Body (JSON)**:

```json
{
  "report": {
    "startDate": "2023-04-01",
    "endDate": "2023-04-04",
    "custodianId": "custodian-456",
    "exchangeId": "exchange-789",
    "settlements": [
      {
        "id": "settlement-123",
        "settlementDate": "2023-04-04",
        "status": "completed",
        "createdAt": "2023-04-04T17:00:00Z",
        "completedAt": "2023-04-04T19:00:00Z"
      }
    ],
    "summary": {
      "totalSettlements": 1,
      "completedSettlements": 1,
      "failedSettlements": 0
    }
  }
}
```

### Error Handling

The REST API uses standard HTTP status codes to indicate the success or failure of a request. In case of an error, the response body will contain an error message:

```json
{
  "error": {
    "code": "invalid_request",
    "message": "Invalid request parameters",
    "details": {
      "field": "name",
      "issue": "Name is required"
    }
  }
}
```

### Implementation Example

```java
// Java example of using the REST API
public class RedisAdminClient {
    private final String baseUrl;
    private final OkHttpClient httpClient;
    private final ObjectMapper objectMapper;
    private String token;
    
    public RedisAdminClient(String baseUrl) {
        this.baseUrl = baseUrl;
        this.httpClient = new OkHttpClient.Builder()
            .connectTimeout(30, TimeUnit.SECONDS)
            .readTimeout(30, TimeUnit.SECONDS)
            .writeTimeout(30, TimeUnit.SECONDS)
            .build();
        this.objectMapper = new ObjectMapper();
    }
    
    public void login(String username, String password) throws IOException {
        Map<String, String> credentials = Map.of(
            "username", username,
            "password", password
        );
        
        RequestBody body = RequestBody.create(
            MediaType.parse("application/json"),
            objectMapper.writeValueAsString(credentials)
        );
        
        Request request = new Request.Builder()
            .url(baseUrl + "/auth/login")
            .post(body)
            .build();
        
        try (Response response = httpClient.newCall(request).execute()) {
            if (!response.isSuccessful()) {
                throw new IOException("Unexpected response code: " + response);
            }
            
            JsonNode responseNode = objectMapper.readTree(response.body().string());
            this.token = responseNode.get("token").asText();
        }
    }
    
    public List<Map<String, Object>> listCustodians() throws IOException {
        Request request = new Request.Builder()
            .url(baseUrl + "/custodians")
            .header("Authorization", "Bearer " + token)
            .build();
        
        try (Response response = httpClient.newCall(request).execute()) {
            if (!response.isSuccessful()) {
                throw new IOException("Unexpected response code: " + response);
            }
            
            JsonNode responseNode = objectMapper.readTree(response.body().string());
            return objectMapper.convertValue(
                responseNode.get("custodians"),
                new TypeReference<List<Map<String, Object>>>() {}
            );
        }
    }
}
```

## WebSocket API

The WebSocket API is used for real-time updates to user interfaces in the Redis Mirror system.

### Connection

To connect to the WebSocket API, use the following URL:

```
wss://{host}/ws/v1
```

### Authentication

To authenticate with the WebSocket API, include the JWT token as a query parameter:

```
wss://{host}/ws/v1?token={token}
```

### Message Format

Messages sent and received over the WebSocket connection are JSON-encoded strings with the following structure:

```json
{
  "type": "message-type",
  "data": {
    // Message-specific data
  }
}
```

### Subscription

To subscribe to updates, send a subscription message:

```json
{
  "type": "subscribe",
  "data": {
    "channel": "channel-name",
    "parameters": {
      // Channel-specific parameters
    }
  }
}
```

### Unsubscription

To unsubscribe from updates, send an unsubscription message:

```json
{
  "type": "unsubscribe",
  "data": {
    "channel": "channel-name"
  }
}
```

### Channels

#### Pledge Updates

**Channel**: `pledges`

**Parameters**:
- `custodianId` (optional): Filter by custodian ID
- `userId` (optional): Filter by user ID
- `assetId` (optional): Filter by asset ID

**Update Message**:

```json
{
  "type": "pledge_update",
  "data": {
    "id": "pledge-123",
    "userId": "user-456",
    "custodianId": "custodian-789",
    "assetId": "BTC",
    "amount": "1.5",
    "status": "confirmed",
    "createdAt": "2023-04-04T10:00:00Z",
    "updatedAt": "2023-04-04T10:01:00Z"
  }
}
```

#### Settlement Updates

**Channel**: `settlements`

**Parameters**:
- `custodianId` (optional): Filter by custodian ID
- `exchangeId` (optional): Filter by exchange ID
- `settlementDate` (optional): Filter by settlement date

**Update Message**:

```json
{
  "type": "settlement_update",
  "data": {
    "id": "settlement-123",
    "custodianId": "custodian-456",
    "exchangeId": "exchange-789",
    "settlementDate": "2023-04-04",
    "status": "completed",
    "createdAt": "2023-04-04T17:00:00Z",
    "updatedAt": "2023-04-04T19:00:00Z"
  }
}
```

### Implementation Example

```javascript
// JavaScript example of using the WebSocket API
class RedisWebSocketClient {
    constructor(baseUrl, token) {
        this.baseUrl = baseUrl;
        this.token = token;
        this.socket = null;
        this.handlers = new Map();
    }
    
    connect() {
        this.socket = new WebSocket(`${this.baseUrl}?token=${this.token}`);
        
        this.socket.onopen = () => {
            console.log('WebSocket connection established');
        };
        
        this.socket.onmessage = (event) => {
            const message = JSON.parse(event.data);
            
            if (this.handlers.has(message.type)) {
                this.handlers.get(message.type).forEach(handler => {
                    handler(message.data);
                });
            }
        };
        
        this.socket.onerror = (error) => {
            console.error('WebSocket error:', error);
        };
        
        this.socket.onclose = () => {
            console.log('WebSocket connection closed');
        };
    }
    
    subscribe(channel, parameters = {}) {
        if (this.socket && this.socket.readyState === WebSocket.OPEN) {
            this.socket.send(JSON.stringify({
                type: 'subscribe',
                data: {
                    channel,
                    parameters
                }
            }));
        }
    }
    
    unsubscribe(channel) {
        if (this.socket && this.socket.readyState === WebSocket.OPEN) {
            this.socket.send(JSON.stringify({
                type: 'unsubscribe',
                data: {
                    channel
                }
            }));
        }
    }
    
    on(messageType, handler) {
        if (!this.handlers.has(messageType)) {
            this.handlers.set(messageType, new Set());
        }
        
        this.handlers.get(messageType).add(handler);
    }
    
    off(messageType, handler) {
        if (this.handlers.has(messageType)) {
            this.handlers.get(messageType).delete(handler);
        }
    }
    
    disconnect() {
        if (this.socket) {
            this.socket.close();
            this.socket = null;
        }
    }
}

// Usage example
const client = new RedisWebSocketClient('wss://example.com/ws/v1', 'your-token');

client.on('pledge_update', (data) => {
    console.log('Pledge update:', data);
});

client.connect();
client.subscribe('pledges', { custodianId: 'custodian-123' });
```

## Summary

Redis Mirror provides several APIs for different components of the system:

1. **Redis Pub/Sub API**: Used for real-time communication between WSPs and exchanges
2. **Redis Stream API**: Used for event sourcing and processing
3. **REST API**: Used for administrative and reporting functions
4. **WebSocket API**: Used for real-time updates to user interfaces

These APIs provide a comprehensive set of tools for implementing and extending the Redis Mirror standard.

---

**Next:**
- [Redis Keys](https://github.com/fxch-ltd/REDIS-Mirror/wiki/Reference-Redis-Keys) - Documentation of Redis key standards