# Offset Router

A smart contract for the Stacks blockchain that automatically routes carbon credit trades to the best available prices across multiple exchanges.

## Overview

Offset Router is a Clarity smart contract that enables efficient carbon credit trading by automatically finding and executing trades at the best available prices across multiple registered exchanges. The contract manages exchange registrations, user credit balances, trade routing, and fee collection in a transparent and automated manner.

## Features

- **Automatic Price Routing**: Automatically routes trades to the exchange offering the best price
- **Multi-Exchange Support**: Supports up to 5 registered carbon credit exchanges
- **Manual Exchange Selection**: Option to override automatic routing and buy from a specific exchange
- **Real-Time Quotes**: Get instant price quotes including fees before executing trades
- **Trade History**: Complete on-chain record of all transactions
- **User Credit Tracking**: Maintains accurate balance of carbon credits per user
- **Fee Management**: Configurable trading fees with maximum limits
- **Exchange Management**: Administrative controls for registering and updating exchanges
- **Volume Statistics**: Tracks total trading volume and fees collected

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks
- **Language**: Clarity 3.0
- **Contract Version**: 1.0.0

### Fee Structure
- **Default Fee**: 0.3% (30 basis points)
- **Maximum Fee**: 10% (1000 basis points)
- **Fee Calculation**: Fees are calculated in basis points where 100 = 1%

### Price Units
- Prices are denominated in micro-STX (1 STX = 1,000,000 micro-STX)
- Carbon credits are measured in tons
- All amounts are stored as unsigned integers

### Error Codes
- `u100`: Not authorized
- `u101`: Exchange not found
- `u102`: Insufficient balance
- `u103`: Invalid amount
- `u104`: Invalid price
- `u105`: Exchange already exists
- `u106`: No exchanges available
- `u107`: Trade failed
- `u108`: Invalid fee

## Installation

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- Node.js v16 or higher (for testing)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd offset-router
```

2. Navigate to the contract directory:
```bash
cd offset-router_contract
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### For Exchange Administrators

#### Register a New Exchange
```clarity
;; Register an exchange with name, price per ton (in micro-STX), and available tons
(contract-call? .offset-router register-exchange
    "GreenExchange"
    u5000000  ;; 5 STX per ton
    u1000)    ;; 1000 tons available
```

#### Update Exchange Information
```clarity
;; Update exchange pricing and availability
(contract-call? .offset-router update-exchange
    u1            ;; exchange ID
    u4500000      ;; new price: 4.5 STX per ton
    u2000         ;; new availability: 2000 tons
    true)         ;; is active
```

#### Set Trading Fee
```clarity
;; Set fee to 0.5% (50 basis points)
(contract-call? .offset-router set-fee u50)
```

#### Withdraw Collected Fees
```clarity
;; Withdraw 100 STX worth of fees
(contract-call? .offset-router withdraw-fees u100000000)
```

### For Buyers

#### Get a Quote
```clarity
;; Get quote for buying 10 tons of carbon credits
(contract-call? .offset-router get-quote u10)

;; Returns:
;; {
;;   exchange-id: u1,
;;   exchange-name: "GreenExchange",
;;   price-per-ton: u5000000,
;;   subtotal: u50000000,
;;   fee: u150000,
;;   total: u50150000
;; }
```

#### Buy Carbon Credits (Auto-Routed)
```clarity
;; Buy 10 tons - automatically routed to best price
(contract-call? .offset-router buy-credits u10)

;; Returns:
;; {
;;   trade-id: u1,
;;   exchange-id: u1,
;;   amount-tons: u10,
;;   total-cost: u50150000,
;;   fee: u150000
;; }
```

#### Buy from Specific Exchange
```clarity
;; Buy 5 tons from exchange ID 2
(contract-call? .offset-router buy-credits-from-exchange u2 u5)
```

#### Check Your Balance
```clarity
;; Check carbon credit balance for a user
(contract-call? .offset-router get-user-balance 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Returns:
;; { balance: u15 }
```

### For Analytics

#### Get Exchange Information
```clarity
;; Get details for exchange ID 1
(contract-call? .offset-router get-exchange u1)

;; Returns:
;; {
;;   name: "GreenExchange",
;;   price-per-ton: u5000000,
;;   available-tons: u990,
;;   is-active: true,
;;   total-traded: u10
;; }
```

#### Get Trade History
```clarity
;; Get trade details by trade ID
(contract-call? .offset-router get-trade u1)

;; Returns:
;; {
;;   buyer: ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM,
;;   exchange-id: u1,
;;   amount-tons: u10,
;;   price-paid: u50000000,
;;   fee-paid: u150000,
;;   block-height: u1234
;; }
```

#### Get Platform Statistics
```clarity
;; Get total trading volume
(contract-call? .offset-router get-total-volume)

;; Get total fees collected
(contract-call? .offset-router get-total-fees-collected)

;; Get current fee rate
(contract-call? .offset-router get-fee-bps)
```

## Contract Functions Documentation

### Public Functions

#### `register-exchange`
Registers a new carbon credit exchange.

**Parameters:**
- `name`: (string-ascii 50) - Exchange name
- `price-per-ton`: uint - Price per ton in micro-STX
- `available-tons`: uint - Initial available inventory

**Returns:** `(response uint uint)` - Exchange ID on success

**Authorization:** Contract owner only

---

#### `update-exchange`
Updates an existing exchange's information.

**Parameters:**
- `exchange-id`: uint - ID of the exchange to update
- `price-per-ton`: uint - New price per ton
- `available-tons`: uint - New available inventory
- `is-active`: bool - Active status

**Returns:** `(response bool uint)`

**Authorization:** Contract owner only

---

#### `buy-credits`
Purchases carbon credits, automatically routing to the best available price.

**Parameters:**
- `amount-tons`: uint - Number of tons to purchase

**Returns:** `(response {...} uint)` - Trade details including trade ID, exchange ID, amount, total cost, and fee

**Side Effects:** Transfers STX from buyer to contract, updates user balance, records trade

---

#### `buy-credits-from-exchange`
Purchases carbon credits from a specific exchange, bypassing automatic routing.

**Parameters:**
- `exchange-id`: uint - Specific exchange to buy from
- `amount-tons`: uint - Number of tons to purchase

**Returns:** `(response {...} uint)` - Trade details

**Side Effects:** Same as `buy-credits`

---

#### `set-fee`
Updates the trading fee rate.

**Parameters:**
- `new-fee-bps`: uint - New fee in basis points (max 1000 = 10%)

**Returns:** `(response bool uint)`

**Authorization:** Contract owner only

---

#### `withdraw-fees`
Withdraws collected fees from the contract.

**Parameters:**
- `amount`: uint - Amount in micro-STX to withdraw

**Returns:** `(response bool uint)`

**Authorization:** Contract owner only

---

### Read-Only Functions

#### `get-exchange`
Retrieves information about a specific exchange.

**Parameters:**
- `exchange-id`: uint

**Returns:** `(optional {...})` - Exchange details or none

---

#### `get-user-balance`
Gets the carbon credit balance for a user.

**Parameters:**
- `user`: principal

**Returns:** `{balance: uint}`

---

#### `get-trade`
Retrieves details of a specific trade.

**Parameters:**
- `trade-id`: uint

**Returns:** `(optional {...})` - Trade details or none

---

#### `get-fee-bps`
Gets the current trading fee rate.

**Returns:** `(response uint uint)` - Fee in basis points

---

#### `get-total-volume`
Gets the total volume of carbon credits traded.

**Returns:** `(response uint uint)` - Total tons traded

---

#### `get-total-fees-collected`
Gets the total fees collected by the contract.

**Returns:** `(response uint uint)` - Total fees in micro-STX

---

#### `get-quote`
Calculates a quote for purchasing carbon credits with automatic routing.

**Parameters:**
- `amount-tons`: uint

**Returns:** `(response {...} uint)` - Quote details including exchange, prices, and fees

---

#### `get-quote-from-exchange`
Calculates a quote for a specific exchange.

**Parameters:**
- `exchange-id`: uint
- `amount-tons`: uint

**Returns:** `(response {...} uint)` - Quote details for the specified exchange

---

## Deployment Guide

### Local Deployment (Devnet)

1. Start the Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
::deploy_contract offset-router
```

3. Register initial exchanges:
```clarity
(contract-call? .offset-router register-exchange "Exchange1" u5000000 u1000)
(contract-call? .offset-router register-exchange "Exchange2" u4800000 u500)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply -p testnet
```

3. Verify the deployment on the Stacks Explorer

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production settings

2. Thoroughly test all functionality on testnet first

3. Deploy to mainnet:
```bash
clarinet deployments apply -p mainnet
```

4. Verify contract deployment and initialize with production exchanges

## Security Notes

### Access Control
- Only the contract owner (deployer) can register exchanges, update exchange data, modify fees, and withdraw collected fees
- All sensitive administrative functions check `tx-sender` against `CONTRACT-OWNER`

### Price Manipulation Protection
- Prices must be greater than zero
- Fees are capped at 10% maximum
- Exchange availability is checked before trade execution

### Fund Safety
- User funds (STX) are transferred to the contract only after validation
- Credits are only issued after successful STX transfer
- All state changes happen atomically within transactions

### Known Limitations
- The contract supports a maximum of 5 exchanges (hardcoded in the routing logic)
- Exchange ID assignment is sequential and cannot be reused
- The best-price algorithm uses a linear comparison (acceptable for up to 5 exchanges)

### Best Practices
- Always call `get-quote` before executing a trade to understand the total cost
- Monitor exchange liquidity regularly to ensure adequate supply
- Set reasonable fee rates to balance revenue with competitive pricing
- Keep exchange information updated to reflect real-time market conditions
- Verify all transactions on the blockchain explorer

### Audit Recommendations
Before using this contract in production:
- Conduct a thorough security audit by qualified Clarity developers
- Perform extensive testing with various edge cases
- Review the exchange comparison logic for potential improvements
- Consider implementing additional access controls for multi-admin scenarios
- Add events/logging for better transaction tracking

## License

This project is licensed under the MIT License.

## Contributing

Contributions are welcome! Please feel free to submit pull requests or open issues for bugs and feature requests.

## Support

For questions or support, please open an issue in the repository.
