# REDIS Mirror Glossary

This document provides definitions for terms used throughout the REDIS Mirror documentation. Understanding these terms is essential for working with the Redis Mirror system.

## A

### ACL (Access Control List)
A feature in Redis 6.0+ that allows fine-grained control over user permissions, enabling administrators to restrict access to specific commands and keys.

### AOF (Append-Only File)
A Redis persistence option that logs every write operation received by the server, which can be replayed at server startup to reconstruct the original dataset.

### Asset
A digital asset (cryptocurrency, token, etc.) that can be pledged and traded within the REDIS Mirror system.

### Asynchronous Processing
A programming paradigm where operations are performed without blocking the main execution thread, allowing the system to continue processing other tasks while waiting for the operation to complete.

## B

### Batch Processing
A technique where multiple operations are grouped together and processed as a single unit to improve efficiency and reduce overhead.

### BOUGHT Assets
Assets that a User has purchased during trading.

## C

### Circuit Breaker
A design pattern that prevents cascading failures by temporarily disabling operations that are likely to fail, allowing the system to recover.

### Credit Inventory (CI)
A record of the credit extended to a User by an Exchange, generally representing the assets that have been pledged from a WSP system.

### Cross-Region Deployment
A deployment strategy where the system is deployed across multiple geographic regions to improve availability and reduce latency for users in different locations.

### Custodian
A firm offering safekeeping of assets as a service, using a proprietary or off-the-shelf Wallet technology, that holds assets on behalf of Users.

## D

### Dead Letter Queue (DLQ)
A queue where messages that cannot be processed successfully are sent for later analysis and potential reprocessing.

### Disaster Recovery
The process of restoring system functionality after a catastrophic failure or event.

## E

### End-of-Day (EoD)
The mutually agreed day/time (e.g. 5pm New York - week days) when the trading day is considered complete and settlement processes begin.

### Exchange
A centralised platform where users can trade digital assets.

### Exponential Backoff
A retry strategy where the wait time between retries increases exponentially, reducing the load on the system during recovery.

### Failover
The process of switching from a failed component to a backup component to maintain system availability.

## G

### Geo-Replication
A replication strategy where data is replicated across multiple geographic regions to improve availability and reduce latency.

## H

### High Availability
A system design approach that aims to ensure a predefined level of operational performance, usually uptime, for a higher than normal period.

### Horizontal Scaling
A scaling strategy where additional nodes are added to a system to handle increased load, as opposed to vertical scaling where resources are added to existing nodes.

## I

### Idempotent Operation
An operation that can be applied multiple times without changing the result beyond the initial application.

## J

### JWT (JSON Web Token)
A compact, URL-safe means of representing claims to be transferred between two parties, commonly used for authentication and authorization.

## K

### Key Namespace
A logical grouping of keys in Redis to avoid collisions and improve organization.

## L

### Leveraged Trading
Trading with borrowed funds to amplify potential returns, which also increases potential losses.

### "Lobster Basket" Policy
The classic TradFi pledge concept where Exchanges can call funds unconditionally but Users need pledgee permission to remove assets

### Load Balancer
A component that distributes network traffic across multiple servers to ensure no single server becomes overwhelmed.

## M

### Master-Replica
A Redis deployment architecture where one Redis instance (the master) accepts write operations and replicates them to one or more replica instances.

### Message Queue
A component that stores messages until they can be processed by a consumer, enabling asynchronous communication between components.

## N

### Non-Custodial
A relationship where users maintain general control and visibility of their assets, rather than transferring them to a third party.

## O

### Off-Exchange
Designate a system where User is allowed to trade with assets that are kept outside of the Exchange and settled later. The primary objective of an EOS solution is to protect Users from possible hacks or bankruptcy of an exchamge.

## P

### Pledge
A commitment by a User to lock assets at their WSP for exclusive use by a designated Exchange until revoked by exclusive agreement of the Exchange.

### Portfolio Margin
A risk-based margin methodology that analyzes the risk of a portfolio as a whole, rather than on a position-by-position basis.

### Pub/Sub
A messaging pattern where publishers send messages to channels without knowledge of subscribers, and subscribers receive messages from channels they have subscribed to.

## R

### RDB (Redis Database)
A point-in-time snapshot of the Redis dataset, used for persistence and backup.

### Reconciliation
The process of verifying that all settlement activities have been completed correctly and that all obligations have been fulfilled.

### Redis
An open-source, in-memory data structure store used as a database, cache, and message broker.

### Redis Cluster
A distributed implementation of Redis that automatically shards data across multiple Redis nodes.

### REDIS Mirror
This standard communication for enabling off-exchange trading using assets that remain securely held at a Wallet Service Provider.

### Redis Sentinel
A high availability solution for Redis that monitors Redis instances and performs automatic failover if the master becomes unavailable.

### Redis Stream
A Redis data type that represents an append-only log, used for event sourcing and processing in Redis Mirror.

### Retry Mechanism
A technique for handling transient failures by automatically retrying failed operations.

## S

### Scaling
The process of increasing or decreasing system resources to handle changes in load.

### Settlement
The process of moving funds resulting from trading activity at the end-of-day, involving the transfer of assets between parties to fulfill obligations created by executed trades.

### Settlement Window
The time period during which settlement activities must be completed.

### Sharding
A database partitioning technique that distributes data across multiple servers to improve performance and scalability.

### SOLD Assets
Assets that a user has sold during trading

### Stateless Service
A service that does not maintain state between requests, making it easier to scale horizontally.

### Stream Entry
A single record in a Redis Stream, consisting of a unique ID and a set of field-value pairs.

## T

### Time To Live (TTL)
The duration for which a key will exist in Redis before being automatically deleted.

### Transaction
A group of commands that are executed as a single atomic operation, ensuring that either all commands succeed or none of them are applied.

## U

### Unpledge
The process of requesting to release pledged assets if they are not consumed by trading.

## V

### Vault
A secure storage system for digital assets, typically with enhanced security measures such as multi-signature requirements and cold storage.

### Vertical Scaling
A scaling strategy where resources (CPU, memory, etc.) are added to existing nodes to handle increased load, as opposed to horizontal scaling where additional nodes are added.

## W

### Wallet Service Provider (WSP)
An entity that provides wallet technology to users to secure storage of digital assets.

### WebSocket
A communication protocol that provides full-duplex communication channels over a single TCP connection, commonly used for real-time updates in web applications.


### Pledge Process
The process by which a user commits to lock assets at their WSP for use on an exchange.

### Settlement Process
The process by which trading activity is reconciled at the end of the day, involving the transfer of assets between parties to fulfill obligations created during trading.

### Reconciliation Process
The process of verifying that all settlement activities have been completed correctly and that all obligations have been fulfilled.

### Error Handling
The process of detecting, responding to, and recovering from error conditions in the system.

## Technical Terms

### Redis Pub/Sub API
The primary mechanism for real-time communication between WSPs and exchanges in the REDIS Mirror system.

### Redis Stream API
Used for event sourcing and processing in the REDIS Mirror system.

### REST API
Used for administrative and reporting functions in the REDIS Mirror system.

### WebSocket API
Used for real-time updates to user interfaces in the REDIS Mirror system.

### Redis Key Standards
Standardized conventions for naming and organizing Redis keys in the REDIS Mirror system.

### Data Structures
The various data structures used to represent and manage the state of the REDIS Mirror system.

## Summary

This glossary provides definitions for terms used throughout the REDIS Mirror documentation. Understanding these terms is essential for working with the REDIS Mirror system effectively.

---

**Next:**
- FAQ - Answers to common questions
- Example-Scenarios - Example scenarios