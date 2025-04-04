# 1:1 Off-Exchange Non-Custodial Pledge Model (Level 0)

The 1:1 Off-Exchange model is the foundational implementation of Redis Mirror, providing a straightforward approach for users to trade on exchanges using assets that remain securely held at their Wallet Service Provider (WSP).

## Overview

In this model, a user of a Redis Mirror-compliant wallet or custodian can "pledge" a portion of their assets to an exchange in a 1:1 ratio without transferring them. The pledge, being treated as "As-Good-As-Cash," allows the exchange to mirror these assets in the user's account for trading purposes.

A real transfer of assets at an agreed End-of-Day (EoD) is expected to settle the trading activity of the user.

```mermaid
flowchart LR
    USER[User] -->|Pledges Assets| WSP[Wallet Service Provider]
    WSP -->|Locks Assets| VAULT[Pledge Vault]
    
    subgraph "Redis Architecture"
        WSP_REDIS[WSP Redis] -->|Replication| REPLICA[Stream-Writeable Replica]
    end
    
    WSP -->|Writes to| WSP_REDIS
    EXCHANGE[Exchange] -->|Writes to Streams Only| REPLICA
    WSP -->|Subscribes to| REPLICA
    REPLICA -->|Notifies of Pledge| EXCHANGE
    EXCHANGE -->|Credits Account| USER_ACCT[User's Exchange Account]
    
    subgraph "End of Day"
        SETTLEMENT[Settlement Process]
    end
    
    USER_ACCT -->|Trading Activity| SETTLEMENT
    VAULT -->|Asset Transfer| SETTLEMENT
```

*Figure 1: High-level overview of the 1:1 Off-Exchange model with stream-writeable replica*

## Key Characteristics

- **Direct Relationship**: Direct pledge relationship between user, WSP, and exchange
- **1:1 Ratio**: Assets pledged at WSP are mirrored exactly 1:1 at the exchange
- **No Leverage**: This model does not provide leverage (hence "Level 0")
- **Direct Settlement**: Settlement occurs directly between the WSP and exchange
- **Asset Segregation**: Each user's pledged assets are tracked separately
- **Stream-Writeable Replica**: Exchange can write to stream keys on the Redis replica

## Detailed Workflow

### Pledge Process

```mermaid
sequenceDiagram
    participant User
    participant WSP as Wallet Service Provider
    participant WSP_Redis as WSP Redis
    participant Replica as Stream-Writeable Replica
    participant Exchange
    
    User->>WSP: Request pledge of assets
    WSP->>WSP: Lock assets in dedicated vault
    WSP->>WSP_Redis: Publish pledge request
    WSP_Redis->>Replica: Replicate data
    WSP->>Replica: Subscribe to responses
    Exchange->>Replica: Poll/Subscribe for requests
    Exchange->>Exchange: Process pledge request
    Exchange->>Replica: Write ack/nack to stream
    WSP->>Replica: Receive ack/nack from stream
    
    alt Pledge Accepted
        Exchange->>Exchange: Credit User's funding account
        Exchange->>Exchange: Record double-entry CI
        WSP->>User: Confirm pledge accepted
    else Pledge Rejected
        WSP->>WSP: Unlock assets
        WSP->>User: Notify pledge rejected
    end
```

*Figure 2: Pledge process sequence with stream-writeable replica*

### Trading Process

Once assets are pledged and credited to the user's exchange account:

1. User moves credited assets where needed to trade (Spot or Derivatives, Options, Margin)
2. If User trades Spot, they decrease their SOLD asset balances and augment BOUGHT assets
3. If User trades Derivatives, they generate realized and unrealized P&L
4. All trading activity is tracked for settlement at the agreed EoD time

### Settlement Process

```mermaid
sequenceDiagram
    participant Exchange
    participant Replica as Stream-Writeable Replica
    participant WSP_Redis as WSP Redis
    participant WSP
    participant User
    
    Exchange->>Exchange: Generate settlement report at EoD
    Exchange->>Replica: Write settlement report to stream
    WSP->>Replica: Read settlement report from stream
    WSP->>WSP_Redis: Update settlement status
    WSP->>User: Notify settlement initiated
    
    WSP->>Exchange: Transfer BOUGHT assets to Funding
    Exchange->>Exchange: Update funding balances
    WSP->>User: Withdraw BOUGHT assets to exit address
    
    Note over WSP,Exchange: After blockchain confirmation
    
    WSP->>Exchange: Deposit SOLD assets to Funding
    Exchange->>Exchange: Decrease Credit Inventory
    Exchange->>Exchange: Mark ledger entries as settled
    
    Exchange->>Replica: Write settlement completion to stream
    WSP->>Replica: Read settlement completion from stream
    WSP->>User: Notify settlement completed
```

*Figure 3: Settlement process sequence with stream-writeable replica*

The settlement process follows these steps:

1. At agreed EoD time, Exchange sums all BOUGHT and SOLD assets plus Derivatives realized negative P&L
2. Exchange produces/sends a Settlement report using an official EoD price to mark-to-market Derivatives
3. WSP transfers all BOUGHT assets to Funding, then withdraws them to User's whitelisted Exit address
4. Once withdrawal(s) are confirmed on the Blockchain, WSP deposits all SOLD assets plus negative realized Derivatives P&L at EoD marked-to-market to User's Funding account at Exchange
5. On receiving assets, Exchange automatically subtracts deposits from existing credits
6. Exchange marks all day's negative ledger entries (SOLD assets, fees, withdrawals etc.) as "settled" for every asset where [assets - credits] >= 0
7. Exchange records day's Settlement as complete when ALL [assets - credits] >= 0 for that day
8. Exchange creates an alert if Settlement is not complete after an agreed time beyond EOD elapsed

## Role-Based Responsibilities

### Exchange Responsibilities

1. Credits assets to User's Funding accounts and records in double-entry a Credit Inventory when WSP sends a User "Pledge request" relayed via REDIS Mirror
2. Agrees and sets bespoke EoD time and settlement window (e.g. 5pm New York; 2h) per User
3. Decreases Credit Inventory automatically when assets are deposited in User's account Funding
4. Marks all day's ledger entries as Settled when all [assets - pledges] >= 0
5. Records when Settlement is complete for compliance and statistics
6. Writes to stream keys on the Redis replica using special ACL permissions

### WSP Responsibilities

1. Creates a dedicated Pledge Vault for each Exchange partner
2. Creates "lobster basket" Policies for Pledge Vaults requiring Exchange permission for User to unlock funds, but allowing Exchange to call on Pledge unconditionally
3. Transmits User's pledge/un-pledge requests to Exchange using REDIS Mirror
4. Generates and sends a Settlement report to User and Exchange at EoD
5. At agreed EoD, transfers User's Net BOUGHT assets to their Exchange Funding account
6. Withdraws Net BOUGHT assets from Funding account to User's designated (whitelisted) Exit address
7. When withdrawal transactions are confirmed on the blockchain, transfers SOLD assets and negative Derivatives P&L from pledge vault to Funding
8. Subscribes to stream events written by the Exchange on the Redis replica

### User Responsibilities

1. Reconciles Settlement report with trades and checks when Settlement is complete
2. Tops-up their WSP Pledge Vaults as needed
3. Ensures sufficient assets are available for settlement

## Credit Inventory Management

All adjustments of "Credit" are subject to Exchange approvals:
- Exchange would reject decrease requests greater than the User's Available Inventory (AI) intentionally made available in the master
- The User can dispose of all balances credited to them since settlement is guaranteed by the pledge

Example notation:
- BTC balance = assets credited by Exchange, plus proceeds of BUY BTC trades, BTC rebates etc.
- BTC:CI = Credit Inventory recorded as BTC owed by User and guaranteed by the WSP's lock

## Example Workflow

Let's walk through a complete example where a User pledges 10 BTC to the Exchange and does one trade - SELL 6 BTC/USDt @ 70,000.

### Step 1: User Pledges Assets

```
        Funding           Spot      
BTC      +10 <-- Exchange "lends"   
BTC:CI   -10 <-- User "owes"        
USDt                                
USDt:CI                             
```

The Exchange credits 10 BTC to the User's Funding account and records a corresponding -10 BTC in the Credit Inventory (CI).

### Step 2: User Sells BTC for USDt

```
        Funding           Spot      
BTC                     10 -6       
BTC:CI   -10    (this is a trade)
USDt                   +420,000     
USDt:CI                             
```

The User sells 6 BTC for 420,000 USDt (at 70,000 per BTC). The Spot account now shows 4 BTC remaining and 420,000 USDt gained.

### Step 3: Settlement Part 1 - WSP Transfers BOUGHT USDt

```
        Funding           Spot    
BTC                         4       
BTC:CI     -10                      
USDt     +420,000  <--      0       
USDt:CI                             
```

At settlement time, the WSP transfers the BOUGHT USDt (420,000) to the User's Funding account.

### Step 4: Settlement Part 2 - User Withdraws USDt

```
        Funding           Spot      
BTC                        4        
BTC:CI   -10                        
USDt  (withdrawn)                   
USDt:CI                              
```

The User withdraws the 420,000 USDt to their external wallet.

### Step 5: Settlement Part 3 - WSP Deposits SOLD Assets

```
        Funding           Spot      
BTC       +6 <--          4         
BTC:CI   -10                        
USDt                                
USDt:CI                             
```

After the USDt withdrawal is confirmed on the blockchain, the WSP deposits 6 BTC (the SOLD assets) from the Pledge Vault to the User's Funding account at the Exchange.

### Step 6: Exchange Reduces Credit Inventory

```
        Funding           Spot      
BTC      6  -6 ↰           4        
BTC:CI  -10 +6 ↲                    
USDt                                
USDt:CI                             
```

The Exchange immediately uses the deposited 6 BTC to reduce the pledge (Credit Inventory).

### Step 7: User Moves Remaining BTC to Spot

```
          Funding           Spot    
BTC                         +10     
BTC:CI     -4                      
USDt                                
USDt:CI                              
```

The User moves all BTC (6 from Funding + 4 from Spot) to their Spot account.

### Step 8: Settlement Completion

```
        Funding           Spot      
BTC       0               10         
BTC:CI   -4 <- (is >=0)<- ↲         
USDt                                
USDt:CI                             
```

When User [assets - pledges] >= 0, Settlement is complete. In this case, the User has 10 BTC in total and owes 4 BTC (Credit Inventory), so the condition is met.

## Security

### "Lobster Basket" Security Pattern

The "lobster basket" policy for Pledge Vaults ensures:
- Users cannot remove pledged assets without WSP permission
- Exchanges can call on Pledges unconditionally
- This creates a secure, one-way commitment that protects all parties

### Redis ACL Security

The Community Edition uses a special Redis ACL configuration that:
- Allows the Exchange to write only to stream keys on the replica
- Restricts the Exchange from accessing other Redis commands
- Maintains security while enabling the necessary communication

Example ACL configuration:
```
user exchange on ><exchange-password> ~* -@all +xadd +auth +ping +info
```

### Settlement Risk Mitigation

The settlement process includes several risk mitigation measures:
- Sequential settlement (BOUGHT assets first, then SOLD assets)
- Blockchain confirmation requirements
- Automated reconciliation
- Alert mechanisms for incomplete settlements

## Implementation Considerations

When implementing the 1:1 Off-Exchange model, consider:

1. **Vault Structure**: How to structure and secure the pledge vaults
2. **Settlement Timing**: Appropriate EoD times and settlement windows
3. **Asset Support**: Which assets to support for pledging
4. **Reconciliation Process**: How to automate and verify settlement
5. **Exception Handling**: Procedures for handling settlement failures
6. **Reporting**: Compliance and operational reporting requirements
7. **Redis Configuration**: Proper setup of the stream-writeable replica with correct ACL rules

## Summary

The 1:1 Off-Exchange Non-Custodial Pledge Model provides a straightforward implementation of Redis Mirror that enables users to trade on exchanges using assets that remain securely held at their WSP. This model offers significant benefits in terms of security, capital efficiency, and operational simplicity, making it an excellent starting point for organizations looking to implement Redis Mirror.

---

**Next:**
- [Integration Guide](https://github.com/fxch-ltd/REDIS-Mirror/wiki/..-Integration/Architecture) - Learn how to integrate with Redis Mirror