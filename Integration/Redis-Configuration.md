# Redis Configuration for Redis Mirror Community Edition

This document provides detailed guidance on configuring Redis for use with the Redis Mirror Community Edition. Proper Redis configuration is essential for ensuring reliable, secure, and performant operation of the Redis Mirror system.

## Redis Version Requirements

Redis Mirror requires Redis 5.0 or later, with Redis 6.0+ recommended for enhanced security features. The following table outlines version-specific features that benefit Redis Mirror implementations:

| Redis Version | Key Features for Redis Mirror |
|---------------|-------------------------------|
| 5.0+ | Stream data type (required for event processing) |
| 6.0+ | ACLs (Access Control Lists) for enhanced security |
| 6.2+ | Client-side caching for improved performance |
| 7.0+ | Functions and library support for complex operations |

## Redis Mirror CE Architecture

The Redis Mirror Community Edition uses a specific Redis architecture:

1. A main Redis instance at the WSP
2. A replica Redis instance with a special ACL configuration that allows the Exchange to:
   - Write specifically to stream keys
   - Read Credit Inventory (CI) values

```mermaid
flowchart LR
    subgraph "WSP Environment"
        WSP[WSP Application]
        WSP_REDIS[WSP Redis]
    end
    
    subgraph "Exchange Environment"
        EXCHANGE[Exchange Application]
        REPLICA[Stream-Writeable Replica]
    end
    
    WSP -->|"Read/Write"| WSP_REDIS
    WSP_REDIS -->|"Replicate"| REPLICA
    EXCHANGE -->|"Write to Streams\nRead CI Values"| REPLICA
    WSP -->|"Subscribe"| REPLICA
```

*Figure 1: Redis Mirror Community Edition architecture*

## Basic Redis Setup

### WSP Redis Configuration

```
# WSP Redis configuration
port 6379
bind 127.0.0.1
protected-mode yes
requirepass "strong_wsp_password_here"
masterauth "strong_wsp_password_here"

# Performance settings
maxmemory 4gb
maxmemory-policy allkeys-lru

# Persistence settings
appendonly yes
appendfsync everysec

# Redis Mirror specific settings
notify-keyspace-events KEA
```

### Stream-Writeable Replica Configuration

This is the key configuration for the Redis Mirror Community Edition:

```
# Stream-Writeable Replica configuration
port 6379
bind 0.0.0.0  # Or specific IP for better security
protected-mode yes
replica-read-only no  # Important: Allow writes but controlled by ACL
replicaof <wsp-redis-ip> <wsp-redis-port>
masterauth "<wsp-redis-password>"

# Performance settings
maxmemory 4gb
maxmemory-policy allkeys-lru

# Persistence settings
appendonly yes
appendfsync everysec

# Redis Mirror specific settings
notify-keyspace-events KEA
```

The critical setting here is `replica-read-only no`, which allows the replica to accept writes. However, this is controlled by ACL rules to ensure security.

## ACL Configuration for Stream-Writeable Replica

The ACL configuration is essential for securing the stream-writeable replica. Here are detailed examples:

### Basic Exchange ACL Configuration

```
# Create users for different components
user default off
user exchange on ><exchange-password> ~* -@all +xadd +get +auth +ping +info
user wsp on ><wsp-password> ~* +@all -@dangerous
```

This configuration:
- Disables the default user for security
- Creates an `exchange` user that can:
  - Use the XADD command (to write to streams)
  - Use the GET command (to read CI values)
  - Use basic connection commands (AUTH, PING, INFO)
- Creates a `wsp` user with full access except dangerous commands

### Restricted Stream Pattern and CI Read ACL

For more security, you can restrict the Exchange to only write to specific stream patterns and read specific CI keys:

```
# Exchange user with restricted stream pattern and CI read access
user exchange on ><exchange-password> ~exchange:stream:* ~CI:* -@all +xadd +get +auth +ping +info
```

This configuration:
- Allows the Exchange to write to streams with keys matching the pattern `exchange:stream:*`
- Allows the Exchange to read keys matching the pattern `CI:*` (Credit Inventory)

### Extended Stream Operations ACL

If the Exchange needs to perform more complex stream operations:

```
# Exchange user with extended stream operations and CI read access
user exchange on ><exchange-password> ~exchange:stream:* ~CI:* -@all +xadd +xrange +xlen +xread +xgroup +xreadgroup +xack +xclaim +xpending +get +auth +ping +info
```

This configuration allows the Exchange to:
- Write to streams (XADD)
- Read from streams (XRANGE, XLEN, XREAD)
- Work with consumer groups (XGROUP, XREADGROUP, XACK, XCLAIM, XPENDING)
- Read Credit Inventory values (GET)
- Perform basic connection operations (AUTH, PING, INFO)

### Testing ACL Configuration

You can test the ACL configuration using the Redis CLI:

```bash
# Test Exchange user permissions
redis-cli -h <replica-host> -p <replica-port> -a <exchange-password> --user exchange ACL WHOAMI
redis-cli -h <replica-host> -p <replica-port> -a <exchange-password> --user exchange ACL LIST

# Test writing to a stream
redis-cli -h <replica-host> -p <replica-port> -a <exchange-password> --user exchange XADD exchange:stream:test * field1 value1

# Test reading a CI value
redis-cli -h <replica-host> -p <replica-port> -a <exchange-password> --user exchange GET CI:user123:BTC

# Test a disallowed command (should fail)
redis-cli -h <replica-host> -p <replica-port> -a <exchange-password> --user exchange SET key value
```

## Redis Mirror Stream Configuration

### Stream Configuration Parameters

For optimal performance with Redis Streams in Redis Mirror:

```
# Stream configuration
stream-node-max-bytes 4096
stream-node-max-entries 100

# Consumer group settings
stream-consumer-group-max-lag 1000
```

### Stream Trimming Strategies

To prevent streams from growing indefinitely:

```
# Automatic trimming when adding messages
XADD stream_name MAXLEN ~ 1000 * field1 value1 field2 value2

# Manual trimming
XTRIM stream_name MAXLEN ~ 1000
```

The `~` character makes the trimming approximate, which is more efficient for large streams.

### Consumer Group Configuration

For reliable message processing:

```
# Create a consumer group starting from the beginning of the stream
XGROUP CREATE stream_name group_name 0 MKSTREAM

# Create a consumer group starting from the latest message
XGROUP CREATE stream_name group_name $ MKSTREAM

# Delete a consumer group
XGROUP DESTROY stream_name group_name

# Remove a specific consumer from a group
XGROUP DELCONSUMER stream_name group_name consumer_name
```

### Stream Monitoring

Monitor stream activity:

```
# Get information about a stream
XINFO STREAM stream_name

# Get information about consumer groups
XINFO GROUPS stream_name

# Get information about consumers in a group
XINFO CONSUMERS stream_name group_name
```

### Advanced Stream Configuration

Redis Mirror relies heavily on streams for communication. Here are additional configuration options for optimizing stream performance:

```
# Client output buffer limits for stream consumers
client-output-buffer-limit normal 0 0 0

# Optimize memory usage for streams
activedefrag yes
active-defrag-ignore-bytes 100mb
active-defrag-threshold-lower 10
active-defrag-threshold-upper 30

# Stream processing performance
io-threads 4  # For Redis 6+ to improve I/O performance
```

## Security Configuration

### Network Security

Configure Redis to use TLS for encrypted communication:

```
# TLS configuration
tls-port 6380
tls-cert-file /path/to/redis.crt
tls-key-file /path/to/redis.key
tls-ca-cert-file /path/to/ca.crt
tls-auth-clients yes
tls-replication yes
```

### Firewall Configuration

Restrict Redis access to only necessary IP addresses:

```
# Bind to specific interfaces
bind 10.0.0.1 10.0.0.2 10.0.0.3
```

## Persistence Configuration

Redis Mirror requires persistence to ensure data durability. Both RDB and AOF can be used, with AOF recommended for production:

```
# RDB persistence
save 900 1
save 300 10
save 60 10000

# AOF persistence
appendonly yes
appendfsync everysec
```

## Deployment Architectures

### Development Environment

```mermaid
flowchart TD
    DEV[Developer] -->|Connect| REDIS[Redis Standalone]
    REDIS -->|Persistence| DISK[Disk Storage]
```

*Figure 2: Development environment architecture*

### Production Environment

```mermaid
flowchart LR
    subgraph "WSP Environment"
        WSP[WSP Application]
        WSP_REDIS[WSP Redis]
        WSP_DISK[WSP Disk Storage]
    end
    
    subgraph "Exchange Environment"
        EXCHANGE[Exchange Application]
        REPLICA[Stream-Writeable Replica]
        REPLICA_DISK[Replica Disk Storage]
    end
    
    WSP -->|"Read/Write"| WSP_REDIS
    WSP_REDIS -->|"Persistence"| WSP_DISK
    WSP_REDIS -->|"Replicate"| REPLICA
    REPLICA -->|"Persistence"| REPLICA_DISK
    EXCHANGE -->|"Write to Streams\nRead CI Values"| REPLICA
    WSP -->|"Subscribe"| REPLICA
```

*Figure 3: Production environment with stream-writeable replica*

## Replication Strategy

### Basic Replication

The Redis Mirror Community Edition uses a specific replication strategy:

```mermaid
flowchart LR
    WSP_REDIS[WSP Redis] -->|"Replicate"| REPLICA[Stream-Writeable Replica]
    
    WSP[WSP Components] -->|"Read/Write"| WSP_REDIS
    WSP -->|"Subscribe"| REPLICA
    
    EXCHANGE[Exchange Components] -->|"Write to Streams\nRead CI Values"| REPLICA
```

*Figure 4: Community Edition replication strategy*

## Backup Strategy

### Automated Backups

Configure automated backups using RDB snapshots:

```
# RDB backup configuration
save 900 1
save 300 10
save 60 10000
dbfilename dump.rdb
dir /var/lib/redis/backup
```

### Backup Script Example

```bash
#!/bin/bash
# Redis backup script for Redis Mirror

DATE=$(date +%Y%m%d%H%M)
REDIS_CLI="/usr/bin/redis-cli"
REDIS_HOST="localhost"
REDIS_PORT="6379"
REDIS_PASS="your_password_here"
BACKUP_DIR="/backup/redis"

# Create backup directory if it doesn't exist
mkdir -p $BACKUP_DIR

# Trigger RDB save
$REDIS_CLI -h $REDIS_HOST -p $REDIS_PORT -a $REDIS_PASS SAVE

# Copy RDB file
cp /var/lib/redis/dump.rdb $BACKUP_DIR/redis_backup_$DATE.rdb

# Compress backup
gzip $BACKUP_DIR/redis_backup_$DATE.rdb

# Remove backups older than 7 days
find $BACKUP_DIR -name "redis_backup_*.rdb.gz" -mtime +7 -delete
```

## Monitoring and Alerting

### Key Metrics to Monitor

| Metric | Description | Warning Threshold | Critical Threshold |
|--------|-------------|-------------------|-------------------|
| **Memory Usage** | Redis memory consumption | 80% | 90% |
| **CPU Usage** | Redis CPU utilization | 70% | 85% |
| **Connected Clients** | Number of connected clients | 80% of maxclients | 90% of maxclients |
| **Command Latency** | Time to execute commands | 1ms | 10ms |
| **Replication Lag** | Delay between master and replicas | 5s | 30s |
| **Stream Operations** | Rate of XADD operations | Varies by implementation | Varies by implementation |
| **CI Read Operations** | Rate of GET operations on CI keys | Varies by implementation | Varies by implementation |
| **Rejected Connections** | Connections rejected due to limits | > 0 | > 10/min |
| **ACL Rejected Commands** | Commands rejected by ACL | > 0 | > 10/min |
| **Stream Length** | Number of entries in key streams | > 10,000 | > 100,000 |
| **Consumer Group Lag** | Messages pending in consumer groups | > 1,000 | > 10,000 |

### Monitoring Tools

1. **Redis INFO Command**: Basic monitoring through the Redis CLI
   ```
   redis-cli -h <host> -p <port> -a <password> INFO
   ```

2. **Redis Exporter for Prometheus**: Comprehensive metrics collection
   ```
   docker run -d --name redis-exporter -p 9121:9121 oliver006/redis_exporter --redis.addr=redis://redis:6379 --redis.password=<password>
   ```

3. **Grafana Dashboard**: Visualization of Redis metrics
   ```
   # Grafana dashboard ID for Redis: 763
   ```

## Troubleshooting

### Common Issues and Solutions

| Issue | Possible Causes | Solutions |
|-------|----------------|-----------|
| **ACL Rejections** | Incorrect ACL configuration | Review ACL rules, check command permissions |
| **Replica Not Accepting Writes** | `replica-read-only` set to yes | Set `replica-read-only no` in replica config |
| **CI Values Not Readable** | Missing GET permission in ACL | Add +get permission and ~CI:* key pattern to ACL |
| **High Memory Usage** | Too many keys, large values | Increase maxmemory, review key expiration policy |
| **Slow Performance** | CPU bottleneck, disk I/O | Optimize persistence settings, increase io-threads |
| **Connection Failures** | Network issues, authentication | Check firewall rules, verify credentials |
| **Replication Lag** | Network bandwidth, high write load | Increase network capacity, optimize write patterns |
| **Stream Processing Delays** | Consumer group issues | Check pending messages, review consumer group configuration |
| **Missing Stream Messages** | Excessive trimming | Adjust MAXLEN settings, increase consumer processing speed |

### Diagnostic Commands

```
# Check Redis status
redis-cli -h <host> -p <port> -a <password> INFO

# Monitor Redis commands in real-time
redis-cli -h <host> -p <port> -a <password> MONITOR

# Check slow log
redis-cli -h <host> -p <port> -a <password> SLOWLOG GET 10

# Check client connections
redis-cli -h <host> -p <port> -a <password> CLIENT LIST

# Check ACL rules
redis-cli -h <host> -p <port> -a <password> ACL LIST

# Check ACL log for rejected commands
redis-cli -h <host> -p <port> -a <password> ACL LOG

# Check stream information
redis-cli -h <host> -p <port> -a <password> XINFO STREAM <stream-name>

# Check consumer group information
redis-cli -h <host> -p <port> -a <password> XINFO GROUPS <stream-name>

# Check pending messages in a consumer group
redis-cli -h <host> -p <port> -a <password> XPENDING <stream-name> <group-name>
```

## Redis Mirror Key Management

### Key Structure

Redis Mirror uses a standardized key structure:

```
custodian:uid:assetid:chainid:b_address:c_requestid:c_request:ci
```

### Stream Key Structure

For stream keys in the Community Edition:

```
exchange:stream:<stream-type>:<identifier>
```

Where:
- `exchange:stream:` is the prefix for all stream keys
- `<stream-type>` can be "pledge", "settlement", "notification", etc.
- `<identifier>` is a unique identifier for the specific stream

### Credit Inventory Key Structure

For Credit Inventory (CI) keys:

```
CI:<user_id>:<asset>
```

Where:
- `CI:` is the prefix for all Credit Inventory keys
- `<user_id>` is the user identifier
- `<asset>` is the asset identifier (e.g., BTC, ETH, USDT)

### Key Expiration Policy

Configure appropriate TTL (Time To Live) for different key types:

| Key Type | TTL | Rationale |
|----------|-----|-----------|
| Session data | 24 hours | Temporary user session information |
| Pledge requests | 1 hour | Pending pledge requests |
| Settlement reports | 7 days | Historical settlement data |
| Credit inventory | No expiration | Critical financial data |

### Key Scanning and Monitoring

Monitor key distribution and patterns:

```
# Scan for keys by pattern
redis-cli -h <host> -p <port> -a <password> --scan --pattern "CI:*:BTC"

# Count keys by pattern
redis-cli -h <host> -p <port> -a <password> --scan --pattern "CI:*:BTC" | wc -l

# Monitor stream activity
redis-cli -h <host> -p <port> -a <password> XINFO STREAM exchange:stream:pledge
```

## Stream Processing Best Practices

### Consumer Group Design

For reliable stream processing:

1. **Create dedicated consumer groups for each processing component**
   ```
   XGROUP CREATE stream_name component_group 0 MKSTREAM
   ```

2. **Use multiple consumers for scalability**
   ```
   # Consumer 1
   XREADGROUP GROUP component_group consumer1 COUNT 10 STREAMS stream_name >
   
   # Consumer 2
   XREADGROUP GROUP component_group consumer2 COUNT 10 STREAMS stream_name >
   ```

3. **Implement proper acknowledgment**
   ```
   # Process message
   process_message(message_id, message_data)
   
   # Acknowledge only after successful processing
   XACK stream_name component_group message_id
   ```

4. **Handle pending messages**
   ```
   # Check for pending messages
   XPENDING stream_name component_group
   
   # Claim and process messages that have been pending too long
   XCLAIM stream_name component_group consumer1 60000 message_id
   ```

### Error Handling

Implement robust error handling:

1. **Retry logic for failed processing**
   ```python
   def process_message(message_id, message_data):
       try:
           # Process message
           # ...
           
           # Acknowledge successful processing
           redis_client.xack(stream_name, group_name, message_id)
       except Exception as e:
           # Log error
           logger.error(f"Error processing message {message_id}: {e}")
           
           # Implement retry with backoff
           if retry_count < max_retries:
               time.sleep(backoff_time)
               process_message(message_id, message_data, retry_count + 1)
           else:
               # Move to dead-letter queue
               redis_client.xadd("dead_letter_queue", {"original_id": message_id, "error": str(e)})
               redis_client.xack(stream_name, group_name, message_id)
   ```

2. **Dead-letter queue for unprocessable messages**
   ```python
   # Check dead-letter queue
   dead_letters = redis_client.xrange("dead_letter_queue", "-", "+")
   
   # Process or alert on dead letters
   for message_id, message_data in dead_letters:
       # Alert operations team
       alert_operations(message_id, message_data)
   ```

## Summary

Proper Redis configuration is essential for a successful Redis Mirror Community Edition implementation. Key considerations include:

1. **Stream-Writeable Replica**: Configure the replica with `replica-read-only no` and proper ACL rules
2. **ACL Configuration**: 
   - Restrict Exchange access to only stream writing operations
   - Allow Exchange to read CI values
3. **Stream Processing**: Implement robust consumer groups with proper error handling
4. **Security**: Configure authentication, ACLs, and network security
5. **Performance**: Tune memory, connection, and I/O settings
6. **Monitoring**: Set up comprehensive monitoring and alerting, especially for ACL rejections and stream processing
7. **Backup**: Implement regular backup procedures

By following these configuration guidelines, you can ensure a reliable, secure, and performant Redis infrastructure for your Redis Mirror Community Edition implementation.

---

**Next:**
- Exchange Integration - Step-by-step integration guide for exchanges
- WSP Integration - Step-by-step integration guide for WSPs