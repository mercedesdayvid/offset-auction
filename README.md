# Offset Auction

A smart contract facilitating Dutch and English auctions for carbon credit batch sales on the Stacks blockchain.

## Description

Offset Auction is a Clarity smart contract that enables transparent and efficient trading of carbon credits through two distinct auction mechanisms. Sellers can create auctions to sell carbon credit batches, while buyers can participate through competitive bidding or direct purchase, depending on the auction type.

## Features

- **Dual Auction Mechanisms**
  - Dutch Auctions: Price decreases over time until a buyer accepts the current price
  - English Auctions: Traditional ascending bid auction where the highest bidder wins

- **Dynamic Pricing**
  - Dutch auctions feature automated price decay based on block height
  - Customizable price decrease rate per block
  - Reserve price protection to prevent underselling

- **Secure Bidding System**
  - Automatic refunds for outbid participants in English auctions
  - Reserve price requirements to ensure minimum value thresholds
  - Bid tracking and validation

- **Auction Management**
  - Sellers can cancel auctions before bids are placed or purchases are made
  - Time-bound auctions with configurable duration in blocks
  - Finalization process for English auctions after completion

- **Transparency**
  - Read-only functions for querying auction details
  - Current price calculation for Dutch auctions
  - Active auction status checking

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Contract Name**: offset-auction
- **Version**: 1.0.0

### Data Structures

**Auction Record**:
- `seller`: Principal address of the auction creator
- `auction-type`: DUTCH_AUCTION (u1) or ENGLISH_AUCTION (u2)
- `carbon-credits`: Number of carbon credits being auctioned
- `start-price`: Initial price (Dutch) or minimum starting bid (English)
- `reserve-price`: Minimum acceptable price
- `start-block`: Block height when auction begins
- `end-block`: Block height when auction ends
- `price-decrease-per-block`: Price reduction rate (Dutch auctions only)
- `current-highest-bid`: Current leading bid amount (English auctions only)
- `current-highest-bidder`: Current leading bidder (English auctions only)
- `finalized`: Whether the auction has concluded
- `winner`: Winning bidder (if any)
- `final-price`: Final sale price

**Bid Record**:
- `auction-id`: Identifier of the auction
- `bidder`: Principal address of the bidder
- `amount`: Bid amount in microSTX
- `block-height`: Block height when bid was placed

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity runtime for development and testing
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks CLI](https://docs.stacks.co/docs/build/cli) for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd offset-auction
```

2. Navigate to the contract directory:
```bash
cd offset-auction_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Creating a Dutch Auction

```clarity
;; Create a Dutch auction for 1000 carbon credits
;; Starting at 500000 microSTX, reserve price 100000 microSTX
;; Duration: 1000 blocks, price decreases by 400 microSTX per block
(contract-call? .offset-auction create-dutch-auction
  u1000          ;; carbon-credits
  u500000        ;; start-price
  u100000        ;; reserve-price
  u1000          ;; duration-blocks
  u400           ;; price-decrease-per-block
)
```

### Creating an English Auction

```clarity
;; Create an English auction for 500 carbon credits
;; Starting bid: 100000 microSTX, reserve price: 200000 microSTX
;; Duration: 500 blocks
(contract-call? .offset-auction create-english-auction
  u500           ;; carbon-credits
  u100000        ;; starting-bid
  u200000        ;; reserve-price
  u500           ;; duration-blocks
)
```

### Buying from a Dutch Auction

```clarity
;; Purchase carbon credits at the current Dutch auction price
(contract-call? .offset-auction buy-dutch-auction u0)
```

### Placing a Bid in an English Auction

```clarity
;; Place a bid of 150000 microSTX in auction 0
(contract-call? .offset-auction place-bid u0 u150000)
```

### Finalizing an English Auction

```clarity
;; Finalize auction 0 after it has ended
(contract-call? .offset-auction finalize-english-auction u0)
```

### Querying Auction Details

```clarity
;; Get details for auction 0
(contract-call? .offset-auction get-auction u0)

;; Get current price for Dutch auction 0
(contract-call? .offset-auction get-dutch-price u0)

;; Check if auction 0 is active
(contract-call? .offset-auction is-auction-active u0)
```

## Contract Functions Documentation

### Public Functions

#### `create-dutch-auction`
Creates a new Dutch auction where the price decreases over time.

**Parameters**:
- `carbon-credits` (uint): Number of carbon credits to auction
- `start-price` (uint): Initial price in microSTX
- `reserve-price` (uint): Minimum acceptable price in microSTX
- `duration-blocks` (uint): Auction duration in blocks
- `price-decrease-per-block` (uint): Price reduction per block in microSTX

**Returns**: `(response uint uint)` - Auction ID on success

**Validations**:
- Carbon credits must be greater than 0
- Start price must be greater than reserve price
- Duration must be greater than 0
- Price decrease per block must be greater than 0

#### `create-english-auction`
Creates a new English auction with ascending bids.

**Parameters**:
- `carbon-credits` (uint): Number of carbon credits to auction
- `starting-bid` (uint): Minimum starting bid in microSTX
- `reserve-price` (uint): Minimum acceptable final price in microSTX
- `duration-blocks` (uint): Auction duration in blocks

**Returns**: `(response uint uint)` - Auction ID on success

**Validations**:
- Carbon credits must be greater than 0
- Starting bid must be greater than 0
- Reserve price must be greater than or equal to starting bid
- Duration must be greater than 0

#### `buy-dutch-auction`
Purchases carbon credits from a Dutch auction at the current price.

**Parameters**:
- `auction-id` (uint): ID of the auction

**Returns**: `(response uint uint)` - Final price paid on success

**Validations**:
- Auction must exist and be a Dutch auction
- Auction must not have ended
- Auction must not be finalized
- Buyer must have sufficient STX

#### `place-bid`
Places a bid in an English auction.

**Parameters**:
- `auction-id` (uint): ID of the auction
- `bid-amount` (uint): Bid amount in microSTX

**Returns**: `(response bool uint)` - true on success

**Validations**:
- Auction must exist and be an English auction
- Auction must not have ended
- Auction must not be finalized
- Bid must be higher than current highest bid
- Bid must meet or exceed starting price

**Note**: Previous highest bidder is automatically refunded.

#### `finalize-english-auction`
Finalizes an English auction after it has ended. Can be called by anyone.

**Parameters**:
- `auction-id` (uint): ID of the auction

**Returns**: `(response bool uint)` - true if reserve met, false otherwise

**Validations**:
- Auction must exist and be an English auction
- Auction must have ended
- Auction must not be finalized

**Behavior**:
- If reserve price met: Transfers payment to seller, awards credits to winner
- If reserve not met: Refunds highest bidder, no winner declared

#### `cancel-auction`
Cancels an auction. Only callable by the seller before any bids or purchases.

**Parameters**:
- `auction-id` (uint): ID of the auction

**Returns**: `(response bool uint)` - true on success

**Validations**:
- Caller must be the seller
- Auction must not be finalized
- For English auctions: No bids must have been placed

### Read-Only Functions

#### `get-auction`
Retrieves complete auction details.

**Parameters**:
- `auction-id` (uint): ID of the auction

**Returns**: `(optional {auction-data})` - Auction record or none

#### `get-dutch-price`
Calculates the current price for a Dutch auction.

**Parameters**:
- `auction-id` (uint): ID of the Dutch auction

**Returns**: `(response uint uint)` - Current price in microSTX

#### `get-bid`
Retrieves bid details for a specific bidder in an auction.

**Parameters**:
- `auction-id` (uint): ID of the auction
- `bidder` (principal): Address of the bidder

**Returns**: `(optional {bid-data})` - Bid record or none

#### `get-auction-nonce`
Returns the next auction ID that will be assigned.

**Returns**: `(response uint uint)` - Next auction ID

#### `is-auction-active`
Checks if an auction is currently active (not ended and not finalized).

**Parameters**:
- `auction-id` (uint): ID of the auction

**Returns**: `(response bool uint)` - true if active, false otherwise

## Deployment Guide

### Deploying to Testnet

1. Configure your Stacks wallet and API key in the environment:
```bash
export STACKS_PRIVATE_KEY=your_private_key
export STACKS_NETWORK=testnet
```

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Deploying to Mainnet

1. Review and test thoroughly on testnet first

2. Update the deployment configuration:
```bash
clarinet deployments generate --mainnet
```

3. Review the generated deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment

1. Verify contract deployment on explorer:
   - Testnet: https://explorer.hiro.so/?chain=testnet
   - Mainnet: https://explorer.hiro.so/

2. Test contract functions with small amounts first

3. Document the deployed contract address for integration

## Security Notes

### Important Considerations

1. **Price Calculation**: Dutch auction prices are calculated based on block height. Ensure the `price-decrease-per-block` parameter is set appropriately to avoid price reaching reserve too quickly or too slowly.

2. **Reserve Price Protection**: Both auction types enforce reserve prices. In English auctions, if the reserve is not met, the highest bidder is refunded and no sale occurs.

3. **Automatic Refunds**: The contract automatically refunds outbid participants in English auctions. Ensure bidders have valid STX addresses.

4. **Finalization Required**: English auctions must be explicitly finalized after ending. Anyone can call the finalization function.

5. **No Carbon Credit Transfer**: This contract handles the auction mechanism and STX transfers only. Actual carbon credit transfers must be handled separately (off-chain or through integration with a carbon credit token contract).

6. **Block Height Dependencies**: Auction timing is based on Stacks block height, which averages ~10 minutes per block. Plan duration accordingly.

7. **Cancellation Restrictions**: Sellers can only cancel auctions before any bids are placed (English) or before purchase (Dutch). Once trading activity begins, cancellation is not allowed.

8. **No Bid Withdrawal**: Once placed, bids in English auctions cannot be withdrawn. They are only refunded when outbid or when reserve is not met.

### Recommended Security Practices

- **Test Thoroughly**: Test all auction scenarios on testnet before mainnet deployment
- **Parameter Validation**: Double-check all auction parameters before creation
- **Monitor Active Auctions**: Track auction status and finalize English auctions promptly after completion
- **Audit**: Consider professional smart contract audit before handling significant value
- **Documentation**: Maintain clear documentation for users about auction mechanics and timing

### Known Limitations

- Carbon credit ownership and transfer must be managed externally
- No partial fills - auctions are for complete batches only
- Auction parameters cannot be modified after creation
- Price calculations assume consistent block times

## Error Codes

- `u100`: Owner only operation
- `u101`: Auction not found
- `u102`: Auction already exists
- `u103`: Auction has ended
- `u104`: Auction has not ended yet
- `u105`: Invalid price
- `u106`: Invalid bid (too low or doesn't meet requirements)
- `u107`: Caller is not the seller
- `u108`: Caller is not the winner
- `u109`: Auction already finalized
- `u110`: Invalid parameters
- `u111`: Auction is active (has bids)

## License

This project's license is not specified. Please contact the project maintainers for licensing information.

## Contributing

Contributions are welcome. Please ensure all changes are thoroughly tested and follow Clarity best practices.

## Support

For issues, questions, or contributions, please open an issue in the project repository.
