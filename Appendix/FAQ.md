# REDIS Mirror Frequently Asked Questions (FAQ)

This document provides answers to common questions about REDIS Mirror. It covers general questions, technical details, implementation considerations, and operational aspects.

## General Questions

### What is REDIS Mirror?

REDIS Mirror is a standardisation of the classic off-exchange model communication intended to be used between Wallet Service Providers (WSPs) or Custodians and Exchanges. It provides their Users non-custodial trading access based on pledged assets mirrored for trading purposes, without actually transferring the assets until settlement.

### Why was REDIS Mirror created?

Redis Mirror was created to address several challenges in the digital asset trading ecosystem:

1. **Security Concerns**: Institutional Users all want non-custodial trading risk mitigation
2. **Lack of Standard**: Exchanges cannot integrate every WSP/Custodian bespoke interface
3. **Simplification**: REDIS Mirror implements years of settlement experience that existing solutions didn't have
4. **Operational efficiency**: By managing one standard, integration, operation and support are all streamlined



### How does REDIS Mirror differ from earlier OES solutions?

From the User's perspective, there are no differences between a REDIS Mirror enabled OES solution and those of other legacy providers.
From the Exchange perspective, pledges are "unconditional" and settlements are independant of User confirmations which make them always more timely.
From the WSP perspective, the re-usable standard makes new Exchange relationships easier to establish.

### What implementation models does REDIS Mirror support?

REDIS Mirror supports the classic 1:1 Off-Exchange Model: A straightforward approach where users pledge assets at their WSP in a 1:1 ratio, which are then mirrored at the exchange for trading purposes.
There are various other Credit-based models that REDIS Mirror can support as managing Credit Requests can be based on other factors than pledged funds. It is conceivable that Exchanges might implement credit-line concepts or variants of loan models using REDIS Mirror. Credit Requests can be accepted on any basis that is contractually agreed between parties.

## Technical Questions

### What technologies does REDIS Mirror use?

REDIS Mirror uses the following technologies:

1. **Redis**: As the primary communication and data storage layer
2. **Redis Pub/Sub**: For real-time communication between WSPs and Exchanges
3. **Redis Streams**: For event sourcing and processing
4. **REST API**: For administrative and reporting functions
5. **WebSocket API**: For real-time updates to user interfaces

### How does REDIS Mirror ensure data consistency?

REDIS Mirror ensures data consistency through several mechanisms:

1. **Atomic Operations**: Using Redis transactions for atomic operations
2. **Event Sourcing**: Using Redis Streams with acks for event sourcing
3. **Reconciliation**: Regular reconciliation of data between WSPs and Exchanges
4. **Idempotent Operations**: Designing operations to be idempotent
5. **Validation**: Validating data before storing it in Redis

### What Redis data structures does REDIS Mirror use?

REDIS Mirror uses the following Redis data structures:

1. **Strings**: For simple values like configuration settings and status flags
2. **Hashes**: For structured data like user profiles and pledge information
3. **Lists**: For ordered collections like event logs and message queues
4. **Sets**: For unordered collections like user permissions and supported assets
5. **Sorted Sets**: For ordered collections with scores like prioritized tasks
6. **Streams**: For append-only collections like event streams and activity logs

### How does REDIS Mirror handle high availability?

Redis Mirror handles high availability through several mechanisms:

1. **Redis Sentinel**: For automatic failover of Redis instances
2. **Redis Cluster**: For horizontal scaling and sharding
3. **Replication**: Using Redis master-replica replication
4. **Circuit Breakers**: To prevent cascading failures
5. **Retry Mechanisms**: To handle transient failures
6. **Dead Letter Queues**: To capture failed operations for later processing

### How does REDIS Mirror scale?

REDIS Mirror scales through several mechanisms:

1. **Horizontal Scaling**: Adding more nodes to handle increased load
2. **Vertical Scaling**: Increasing resources on existing nodes
3. **Caching**: Using caching to reduce load on core systems
4. **Asynchronous Processing**: Processing non-critical operations asynchronously
5. **Load Balancing**: Distributing load across multiple nodes
6. **Sharding**: Partitioning data across multiple Redis instances

## Implementation Questions

### How do I implement REDIS Mirror as a WSP?

To implement Redis Mirror as a WSP, you need to:

1. **Set up Redis**: Configure Redis with appropriate security and high availability
2. **Implement Redis Adapter**: Create a component to handle communication with Redis
3. **Implement Credit Manager**: Create a component to handle user credit requests
4. **Implement Vault Manager**: Create a component to securely store pledged assets
5. **Implement Settlement Manager**: Create a component to handle settlement processes
6. **Integrate with User Interface**: Provide a user interface for pledge management

Detailed implementation guidance can be found in the WSP Integration Guide.

### How do I implement REDIS Mirror as an exchange?

To implement Redis Mirror as an exchange, you need to:

1. **Set up Redis**: Configure Redis with appropriate security and high availability
2. **Implement Redis Adapter**: Create a component to handle communication with Redis
3. **Implement Credit Manager**: Create a component to handle credit inventory
4. **Integrate with Account System**: Update user accounts based on credit changes
5. **Implement Settlement Service**: Create a component to handle settlement processes
6. **Implement Reconciliation Engine**: Create a component to verify settlement completion

Detailed implementation guidance can be found in the Exchange Integration Guide.

### What are the security considerations for implementing REDIS Mirror?

Security considerations for implementing REDIS Mirror include:

1. **Redis Security**: Configuring Redis with appropriate security measures
2. **Authentication**: Implementing strong authentication for all components
3. **Authorization**: Implementing proper access controls
4. **Encryption**: Encrypting sensitive data in transit and at rest
5. **Vault Security**: Implementing policies for pledged assets
6. **Audit Logging**: Logging all security-relevant events
7. **Monitoring**: Monitoring for security incidents

### How do I handle errors in REDIS Mirror?

Error handling in Redis Mirror involves:

1. **Detection**: Detecting errors through monitoring and logging
2. **Logging**: Logging errors with appropriate context
3. **Retry**: Implementing retry mechanisms for transient errors
4. **Circuit Breakers**: Implementing circuit breakers to prevent cascading failures
5. **Dead Letter Queues**: Capturing failed operations for later processing
6. **Alerting**: Alerting operators to critical errors
7. **Recovery**: Implementing recovery procedures for different error scenarios

Detailed error handling guidance can be found in the Error Handling Guide.

### How do I test my REDIS Mirror implementation?

Testing a Redis Mirror implementation involves:

1. **Unit Testing**: Testing individual components in isolation
2. **Integration Testing**: Testing interactions between components
3. **End-to-End Testing**: Testing complete workflows
4. **Performance Testing**: Testing system performance under load
5. **Security Testing**: Testing system security
6. **Chaos Testing**: Testing system resilience to failures
7. **Monitoring**: Monitoring system behavior during testing

## Operational Questions

### How does settlement work in Redis Mirror?

Settlement in Redis Mirror occurs at a mutually agreed end of trading day (e.g. 5pm New York) and involves:

1. **Settlement Report**: The Exchange generates and sends a settlement obligations report
2. **Asset Transfers**: Exchange pulls owed assets to User's Exchange master/funding account via WSP's API
3. **Credit Reduction**: Exchange reduces the user's credit in its books, WSP modifies CI values
4. **Reconciliation**: Exchange verifies that [assets - credits] >= 0
5. **Completion**: Exchange records and sends e-Mail to report settlement is complete

Detailed settlement process information can be found in the Settlement Process Guide.

### What happens if settlement fails?

If settlement fails, the following steps are taken:

1. **Identification**: The failure is identified through monitoring and alerts
2. **Investigation**: The cause of the failure is investigated
3. **Resolution**: The issue is resolved, which may involve:
   - Retry pull via WSP API
   - Extending the settlement window
   - Manual intervention
4. **Documentation**: The failure and resolution are documented

### How do I monitor my REDIS Mirror implementation?

Monitoring a REDIS Mirror implementation involves:

1. **Key Metrics**: Monitoring key metrics such as:
   - Redis connection status
   - Pledge success rate
   - Settlement success rate
   - System performance
   - Error rates
2. **Logging**: Collecting and analyzing logs
3. **Alerting**: Setting up alerts for critical issues
4. **Dashboards**: Creating dashboards for operational visibility
5. **Tracing**: Implementing distributed tracing for request flows

### How do I upgrade my REDIS Mirror implementation?

Upgrading a REDIS Mirror implementation involves:

1. **Planning**: Planning the upgrade process
2. **Testing**: Testing the upgrade in a non-production environment
3. **Backup**: Backing up data before the upgrade
4. **Deployment**: Deploying the upgrade
5. **Verification**: Verifying the upgrade was successful
6. **Rollback**: Having a rollback plan in case of issues

### How do I troubleshoot issues in REDIS Mirror?

Troubleshooting issues in REDIS Mirror involves:

1. **Identification**: Identifying the issue through monitoring and logs
2. **Isolation**: Isolating the component or interaction causing the issue
3. **Investigation**: Investigating the root cause
4. **Resolution**: Resolving the issue
5. **Verification**: Verifying the issue is resolved
6. **Documentation**: Documenting the issue and resolution

## Model-Specific Questions

### What is the 1:1 Off-Exchange Model?

The 1:1 Off-Exchange Model is the foundational OES implementation, providing a straightforward approach for users to trade on exchanges using assets that remain securely held at their WSP. In this model:

1. Users select assets at their WSP to be pledge to a designated Exchange
2. The Exchange accepts (or refuses) to extend credit to User based on the guarantee
3. Exchange adds assets to User's account and records the credit in its books
4. WSP records Credit Inventory in a Redis Key called CI
3. Users can trade using the mirrored assets
4. Settlement of used assets occurs automatically at agreed EoD between Exchange and WSP

Detailed information can be found in the 1:1 Off-Exchange Model Guide.

## Integration Questions

### How does REDIS Mirror integrate with existing systems?

REDIS Mirror integrates with existing systems through:

1. **Redis Adapter**: A component that handles communication with Redis
2. **API Integration**: Integration with existing APIs
3. **Event-Driven Architecture**: Using events to communicate between systems
4. **Data Synchronization**: Synchronizing data between systems
5. **Reconciliation**: Regular reconciliation of data between systems

### What are the prerequisites for implementing REDIS Mirror?

Prerequisites for implementing Redis Mirror include:

1. **Redis**: A Redis server or cluster
2. **Development Resources**: Skilled developers familiar with Redis
3. **Integration Points**: Identified integration points with existing systems
4. **Security Infrastructure**: Appropriate security measures
5. **Monitoring Infrastructure**: Monitoring and alerting capabilities

### How long does it take to implement Redis Mirror?

Implementation time varies depending on the complexity of the parties existing systems. On average we suggest to plan typically 2-3 months for a first implementation.

Factors that affect implementation time include:
- Existing system complexity
- Integration requirements
- Development resources
- Testing requirements
- Operational readiness

## Compliance Questions

### What compliance considerations are there for REDIS Mirror?

Compliance considerations for Redis Mirror include:

1. **Regulatory Requirements**: Verify compliance with relevant regulations
2. **Reporting**: Verify regulatory reporting requirements r.e. using REDIS
4. **Audit**: Verify company audit requirements
5. **Data Protection**: Data protection and privacy requirements in appropriate jurisdiction

### How does REDIS Mirror handle regulatory reporting?

REDIS Mirror supports regulatory reporting through:

1. **Settlement Reports**: Detailed reports of settlement activities
2. **Audit Logs**: Comprehensive logs of all activities
3. **Data Retention**: Appropriate data retention policies
4. **Reporting APIs**: Possibility of APIs for generating regulatory reports
5. **Reconciliation**: Regular reconciliation of data for accuracy

## Summary

This FAQ provides answers to common questions about Redis Mirror. If you have additional questions, please refer to the relevant sections of the documentation or contact the Redis Mirror team.

---

**Next:**
- Example-Scenarios - Example scenarios