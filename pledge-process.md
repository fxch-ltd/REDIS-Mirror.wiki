# Pledge Process

This document explains the pledge process in REDIS Mirror, which allows users to pledge assets at a Wallet Service Provider (WSP) for trading on an Exchange.

## Overview

The pledge process enables a User to pledge assets held at a WSP to an Exchange without transferring them. The Exchange then mirrors these assets in the User's account for trading purposes.

```mermaid
sequenceDiagram
    participant User
    participant WSP
    participant Redis
    participant Exchange
    
    User->>WSP: Request to pledge assets
    WSP->>WSP: Lock assets in vault
    WSP->>Redis: Publish Credit Request
    Redis->>Exchange: Notify Credit Request
    Exchange->>Exchange: Validate Request
    Exchange->>Redis: Publish Credit Response
    Redis->>WSP: Notify Credit Response
    
    alt Request Accepted
        Exchange->>Exchange: Credit User Account
        WSP->>Redis: Update CI Key
        WSP->>User: Confirm pledge accepted
    else Request Rejected
        WSP->>WSP: Unlock assets
        WSP->>User: Notify rejection
    end
```

## Credit Request Format

```json
{
  "custodian": "fireblocks", 
  "request_id": "12h456k89", 
  "uid": "295478", 
  "timestamp": 1723629590, 
  "asset": "usdt", 
  "c_change": "+200000", 
  "ci": "1200000", 
  "chain": "Ethereum", 
  "address": "12btB5jnZii5seBtuAVYCmD2f3n4nKGZEv"
}
```

## Pledge Process Steps

1. **User Initiates Pledge**
   - User requests to pledge assets via WSP UI/API
   - Specifies asset type, amount, and target Exchange

2. **WSP Locks Assets**
   - WSP verifies User has sufficient assets
   - Locks the pledged assets in a secure vault
   - Prepares Credit Request message

3. **WSP Publishes Credit Request**
   - WSP publishes Credit Request to Redis stream
   - Request includes User ID, asset details, and amount

4. **Exchange Validates Request**
   - Exchange receives notification of Credit Request
   - Performs validation:
     - Custodian validation: Is the WSP recognized?
     - Account validation: Does the User ID exist?
     - Asset validation: Is the asset supported?
     - Risk validation: Is the amount within risk parameters?
     - Asset backing: Does the wallet address contain sufficient assets?

5. **Exchange Processes Accepted Request**
   - Credits the User's Master/Funding account with the pledged amount
   - Records the credit in its internal ledger
   - Publishes acceptance response to Redis stream

6. **WSP Updates Credit Inventory**
   - WSP receives acceptance notification
   - Updates the CI key in Redis to reflect the granted credit
   - Format: `ci:<custodian>:<user_id>:<exchange>`

7. **User Can Begin Trading**
   - User now sees the credited assets in their Exchange account
   - Can use these assets for trading

## Response Format

```json
{
  "custodian": "fireblocks", 
  "request_id": "12h456k89", 
  "uid": "295478", 
  "timestamp": 1723643156, 
  "asset": "usdt", 
  "c_change": "+200000", 
  "ci": "1200000", 
  "status": "accepted", 
  "reject_reason": "n.a."
}
```

## Implementation Example

```
# User requests credit increase of 10 BTC
# Exchange validates and approves the request

# Step 1: Exchange credits the Master/Funding account
# (Exchange internal operation)

# Step 2: WSP Record the new Credit Inventory
HSET CI:295478:BTC timestamp "2023-04-04T12:00:00" amount 10.0

# Step 3: Confirm the credit increase
XADD mirror:credit:response * custodian ledger request_id 12h456k89 uid 295478 timestamp 1723643156 asset btc c_change +10.0 ci 10.0 status accepted reject_reason n.a.
```

---

**Next:**
- [Credit Inventory Management](credit-inventory-management) - For un-pledge process and CI management
- [Settlement Process](settlement-process) - For end-of-day settlement details
