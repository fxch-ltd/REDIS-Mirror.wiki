# 1:1 Off-Exchange Non-Custodial Pledge Model

The 1:1 Off-Exchange model is the foundational implementation of REDIS Mirror, providing a straightforward approach for WSPs or Custodians to offer their Users to trade on exchanges using assets that remain securely held in their Wallets or Custody account.

## Overview

In this model, a User of a REDIS Mirror-compliant Wallet or Custodian can "pledge" a portion of their assets to a designated Exchange in a 1:1 ratio without transferring them. The pledge, being treated "As-Good-As-Cash," allows the Exchange to "mirror" these assets in the User's Exchange account for trading purposes.

A real daily transfer of assets at a mutually agreed End-of-Day (EoD) is expected to settle the trading activity of the user.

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

- **Direct Relationship**: Direct pledge relationship between User, WSP, and Exchange
- **1:1 Ratio**: Assets pledged at WSP are mirrored exactly 1:1 at the Exchange
- **No Leverage**: This model does not provide leverage (Exchange can offer it internally)
- **Direct Settlement**: Settlement occurs directly between the WSP and Exchange
- **Asset Segregation**: Each User's pledge reserves (locks) assets for 1 and one only Exchange
- **Stream-Writeable Replica**: Exchange can read and write to stream keys on the Redis replica

## Detailed Workflow

### Pledge Process

User operates his Wallet or instructs his Custodian:

1. User selects part of his assets he wants to pledge
2. User designate an Exchange to pledge his selected assets to
3. System uses Redis stream to inform Exchange of Pledge and request equivalent Credit
4. Exchange responds (accept or reject Credit Request) via a Redis stream
5. System records Credit Inventory (if accepted) in a CI Key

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

### Trading

Once assets are credited to User's master/funding Exchange account:

1. User moves credited assets where needed (Spot, Derivatives, Options or Margin account)
2. User trades generate asset increse/decrease, realized and unrealized P&L like usual
3. All asset balances (including Credited assets) are changing until mutually agreed the EoD time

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

1. At the agreed EoD time, Exchange snapshots all User asset balances
2. Exchange records Settlement Obligations for all assets which have Credit Inventory (CI): Asset(Balance) - Asset(CI) < 0
3. Exchange sends a Settlement Obligation report to User's e-Mail
4. Exchange uses WSP-provided API to call (transfer) the above owed assets to User's whitelisted master/funding account*
5. WSP decreases CI values with the above calls on Pledged assets (transfers)
6. On transfer completion, Exchange verifies its own credit records match Redis Credit Inventories CI Key values
7. When ALL Settlement Obligations are blockchain confirmed, Exchange records day's Settlement as complete
8. Exchange sends "settlement complete" e-Mail report to User

## Role-Based Responsibilities

### Exchange Responsibilities

1. Respond to Credit Requests and credit assets to User's Funding account if "accepted"
2. Keep internal records of credit given to User, check vs. Credit Inventory (CI) Key
3. Agree and set bilaterally EoD time for each User (e.g. 5pm New York; 5pm London or 5pm Hong Kong)
4. Decrease internal credit records automatically when assets are called from Pledge account
4. Mark and report settlement is complete when all owed assets transfers are in


### WSP or Custodian Responsibilities

1. Create a dedicated Pledge Vault for each Exchange partner
2. Establish policies for Pledge Vaults allowing Exchange to call on Pledge assets unconditionally but requiring Exchange permission to remove funds (un-pledge)
3. Transmit User's pledge/un-pledge (credit requests) to Exchange using Redis Stream
4. Record Credit Inventory (CI) in Redis when Exchange accepts Credit Requests
5. When Exchange pulls on pledged funds (settlement), decrease Credit Inventory (CI) in Redis accordingly

### User Responsibilities

1. Reconcile Settlement Obligation report, check when Settlement is complete
2. Top-up WSP Pledge Vaults as needed
3. Withdraw funds anytime (or continuously) to match own risk policies*

* All funds on Exchange account "belong" to User, including those credited by Exchange (Pledge is "as-good-as-cash"). User is encouraged to remove proceeds of his trading whenever amounts reach his risk policies: no need to wait for settlement time.

## Credit Inventory Management

All adjustments of "Credit" are subject to Exchange approvals:
- When User tries to un-pledge funds, Exchange checks "Available Inventory" intentionally made available in his Master/Funding account
- If Exchange accepts, it decreases User's real inventory and its own internal credit record equally
- WSP adjusts down CI Keys accordingly

Example notation:
- BTC balance = assets credited by Exchange, plus proceeds of BUY/SELL BTC trades, BTC rebates etc.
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

The Exchange credits 10 BTC to the User's Funding account and records a corresponding -10 BTC in its own credit records. WSP records a similar value in Credit Inventory (CI) Key.

### Step 2: Trading - User Sells BTC for USDt

```
        Funding           Spot      
BTC                     10 -6 (this is a trade)
BTC:CI   -10                        
USDt                   +420,000     
USDt:CI                             
```

The User sells 6 BTC for 420,000 USDt (at 70,000 per BTC). The Spot account now shows 4 BTC remaining and 420,000 USDt gained.

### Step 3: Withdrawal - User Transfers his BOUGHT USDt to his Master/Funding

```
        Funding           Spot    
BTC                         4       
BTC:CI     -10                      
USDt     +420,000  <--      0       
USDt:CI                             
```


### Step 4: Withdrawal - User takes is USDt out (anytime)

```
        Funding           Spot      
BTC                        4        
BTC:CI   -10                        
USDt  (withdrawn)                   
USDt:CI                              
```

The User withdraws the 420,000 USDt to an external wallet (he could withdraw to re-pledge them if they wished to).

### Step 5: Settlement - Exchange pulls on Pledge assets

```
        Funding           Spot      
BTC       +6 <-- deposit   4        
BTC:CI   -10                        
USDt                                
USDt:CI                             
```

The Exchange pulls 6 BTC (the SOLD assets) from the Pledge Vault to the User's Funding account at the Exchange and reduces its internal credit records.

### Step 6: Settlement - Exchange (continued)

```
        Funding           Spot      
BTC      6  -6 ↰ <- offset  4       
BTC:CI  -10 +6 ↲ <- decreased       
USDt                                
USDt:CI                             
```

The WSP uses the pulled assets (6 BTC) to reduce Credit Inventory (CI)

### Step 7: Settlement complete

```
          Funding           Spot    
BTC                          4       
BTC:CI     -4                        
USDt                                 
USDt:CI                              
```


## Security

### "Lobster Basket" Security Pattern

The "lobster basket" policy for Pledge Vaults ensures:
- Users cannot remove pledged assets without WSP permission
- Exchanges can call on Pledges unconditionally

In essence, this is a one-way unconditional commitment that protects Exchange's real cash loan. Like TradFi Pledges, it does not protect User from Exchange fraudulent appropriation, but User has the right to withdraw balances anytime which would exposes Exchange unduly if executing the pledge was conditional.
Note: that Exchange takes the risk of WSP Pledge policies or software malfunction

### Redis ACL Security

REDIS Mirror uses a special Redis ACL configuration that:
- Allows the Exchange to write only to stream keys (Credit Response strem) on the replica
- Restricts the Exchange from accessing other Redis commands (read-only)
- Maintains security while enabling the necessary communication

Example ACL configuration:
```
user exchange on ><exchange-password> ~* -@all +xadd +auth +ping +info
```

### Settlement Risk Mitigation

The settlement process includes several risk mitigation measures:
- User can withdraw ANY funds when he pleases
- Exchange issues an informative Settlement Obligations report, can be basis for complaint or legal action
- Blockchain confirmation proofs of transfers
- Timed Alert mechanisms for incomplete of failed settlements

## Implementation Considerations

When implementing the 1:1 Off-Exchange model, Exchange, WSP's and Custodians must consider:

1. **Vault Structure**: How to structure and secure the pledge vaults
2. **Settlement Timing**: Agree EoD times and settlement window (before triggering alerts)
3. **Asset Support**: Which assets to support for pledging (Exchange will reject Credit Requests for unsupported assets)
4. **Reconciliation Process**: How to automate and verify settlement (Exchange calculations)
5. **Exception Handling**: Procedures for handling settlement failures
6. **Reporting**: Compliance and operational reporting requirements
7. **Redis Configuration**: Proper setup of the stream-writable replica, with correct ACL rules and Key naming conventions

## Summary

The 1:1 Off-Exchange Non-Custodial Pledge Model is a REDIS Mirror standard implementation that enables Users to trade on Exchanges using assets that remain securely held at their WSP/Custodians. This model offers significant benefits in terms of security and operational simplicity, making it an excellent use case for organisations looking to implement REDIS Mirror.

---

**Next:**
- Integration Guide - Learn how to integrate with Redis Mirror