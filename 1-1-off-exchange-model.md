# 1:1 Off-Exchange Non-Custodial Pledge Model

The 1:1 Off-Exchange model is the foundational implementation of REDIS Mirror, providing a straightforward approach for WSPs or Custodians to offer their Users to trade on exchanges using assets that remain securely held in their Wallets or Custody account.

## Overview

In this model, a User of a REDIS Mirror-compliant Wallet or Custodian can "pledge" a portion of their assets to a designated Exchange in a 1:1 ratio without transferring them. The pledge, being treated "As-Good-As-Cash," allows the Exchange to "mirror" these assets in the User's Exchange account for trading purposes.

A real daily transfer of assets at a mutually agreed End-of-Day (EoD) is expected to settle the trading activity of the user.


## Key Characteristics

- **Direct Relationship**: Direct pledge relationship between User and Exchange (WSP only tech)
- **1:1 Ratio**: Assets pledged at WSP are mirrored exactly 1:1 at the Exchange
- **No Leverage**: This model does not provide leverage (Exchange can offer it internally)
- **Direct Settlement**: Settlement occurs directly between the WSP and Exchange
- **Asset Segregation**: Each User's pledge reserves (locks) assets for 1 and one Exchange only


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


### Step 4: Withdrawal - User takes his USDt out (anytime)

```
        Funding           Spot      
BTC                        4        
BTC:CI   -10                        
USDt       0 (withdrawn)                   
USDt:CI                              
```

The User withdraws the 420,000 USDt to an external wallet (he could withdraw to re-pledge them if he wished to).

### Step 5: Settlement - Exchange pulls 6 out of the 10 Pledge BTCs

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

The WSP uses the pulled assets (6 BTC) to reduce the BTC Credit Inventory (CI)

### Step 7: Settlement complete

```
          Funding           Spot    
BTC                          4       
BTC:CI     -4                        
USDt                                 
USDt:CI                              
```


### WSP pledge policies

The policy applied to Pledge Vaults ensures:
- Users cannot remove pledged assets without Exchange permission
- Exchange can call on Pledged assets unconditionally

The pledge is an unconditional commitment that protects Exchange's real asset loans. Similar to TradFi Pledges, it does not protect User from Exchange fraudulent appropriation. Since the User can dispose of his balances as he pleases (losses or withdrawals), the Exchange would be financially exposed if the pledge was conditional.
Note: that Exchange remains exposed to the WSP policies or software malfunction.


### Settlement

The settlement process includes:
- Exchange issues an informative Settlement Obligations report, can be basis for complaint or legal action is erroneous or fraudulent
- User can withdraw ANY funds when he pleases
- Blockchain confirmations proves settlement transfers
- Timed Alert mechanisms for incomplete of failed settlements

## Other Considerations

When implementing the 1:1 Off-Exchange model, Exchanges, WSPs and Custodians must consider:

1. **Vault Structure**: How to structure and secure the pledge vaults
2. **Settlement Timing**: Agree EoD times and settlement window (before triggering alerts)
3. **Asset Support**: Which assets to support for pledging (Exchange will reject Credit Requests for unsupported assets)
4. **Reconciliation Process**: How to automate and verify settlement (Exchange calculations)
5. **Exception Handling**: Procedures for handling settlement failures
6. **Reporting**: Compliance and operational reporting requirements

## Summary

The 1:1 Off-Exchange Non-Custodial Pledge Model is a REDIS Mirror standard implementation that enables Users to trade on Exchanges using assets that remain securely held at their WSP/Custodians.

---

**Next:**
- Integration Guide - Learn how to integrate with Redis Mirror
