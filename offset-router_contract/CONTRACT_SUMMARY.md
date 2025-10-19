# Offset Router Smart Contract

## Overview
The offset-router is a Clarity smart contract for the Stacks blockchain that automatically routes carbon credit trades to the best available prices across multiple exchanges.

## Features

### Core Functionality
1. **Exchange Management**
   - Register multiple carbon credit exchanges
   - Update pricing and availability
   - Enable/disable exchanges

2. **Automatic Price Routing**
   - Automatically finds the best price across all active exchanges
   - Checks availability before routing
   - Supports up to 5 exchanges

3. **Trading Functions**
   - `buy-credits`: Automatically routes to the best price
   - `buy-credits-from-exchange`: Buy from a specific exchange
   - Fee system (default 0.3%, max 10%)

4. **User Balance Tracking**
   - Tracks carbon credits owned by each user
   - Maintains complete trade history

5. **Read-Only Functions**
   - Get price quotes (with or without routing)
   - Check exchange information
   - View user balances
   - View trade history
   - View contract statistics

### Key Functions

#### Public Functions (Owner Only)
- `register-exchange(name, price-per-ton, available-tons)` - Register a new exchange
- `update-exchange(exchange-id, price-per-ton, available-tons, is-active)` - Update exchange
- `set-fee(new-fee-bps)` - Adjust trading fee
- `withdraw-fees(amount)` - Withdraw collected fees

#### Public Functions (Anyone)
- `buy-credits(amount-tons)` - Buy with automatic routing
- `buy-credits-from-exchange(exchange-id, amount-tons)` - Buy from specific exchange

#### Read-Only Functions
- `get-exchange(exchange-id)` - Get exchange details
- `get-user-balance(user)` - Get user's credit balance
- `get-trade(trade-id)` - Get trade details
- `get-fee-bps()` - Get current fee
- `get-total-volume()` - Get total trading volume
- `get-total-fees-collected()` - Get total fees
- `get-quote(amount-tons)` - Get quote with auto-routing
- `get-quote-from-exchange(exchange-id, amount-tons)` - Get quote from specific exchange

## Technical Details

- **Language**: Clarity 3
- **Blockchain**: Stacks
- **Pricing**: Prices in micro-STX (1 STX = 1,000,000 micro-STX)
- **Carbon Credits**: Measured in tons
- **Maximum Exchanges**: 5 (can be extended)

## Error Codes
- `u100`: Not authorized
- `u101`: Exchange not found
- `u102`: Insufficient balance
- `u103`: Invalid amount
- `u104`: Invalid price
- `u105`: Exchange already exists
- `u106`: No exchanges available
- `u107`: Trade failed
- `u108`: Invalid fee

## Compilation Status
✅ Contract compiles successfully with Clarinet
⚠️ 6 warnings (standard Clarity analyzer notices for unchecked data - expected behavior)

## Next Steps
1. Write comprehensive unit tests
2. Deploy to testnet
3. Test with real exchanges
4. Add additional features as needed
