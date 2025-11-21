# Collectible Trading Card Vault

A secure, feature-rich smart contract built on the Stacks blockchain using Clarity for managing, trading, and selling collectible trading cards.

## Overview

The Collectible Trading Card Vault enables users to mint unique digital trading cards, list them for sale on a decentralized marketplace, and execute peer-to-peer trades with other collectors. The contract includes built-in security measures, platform fees, and comprehensive ownership tracking.

## Features

| Feature | Description |
|---------|-------------|
| **Minting** | Create new cards with custom metadata, rarity, and edition info |
| **Marketplace** | List cards for sale, update prices, and purchase with STX |
| **P2P Trading** | Create, accept, reject, or cancel trade offers between users |
| **Transfers** | Direct card transfers between wallets |
| **Burning** | Permanently destroy owned cards |
| **Fee System** | Configurable platform fee (default 2.5%) on sales |

## Contract Functions

### Card Management
- `mint-card` - Create a new collectible card
- `transfer-card` - Transfer ownership to another user
- `burn-card` - Permanently destroy a card

### Marketplace
- `list-card-for-sale` - List a card with a specified STX price
- `update-listing-price` - Modify the price of an active listing
- `unlist-card` - Remove a card from the marketplace
- `buy-card` - Purchase a listed card

### Trading
- `create-trade-offer` - Propose a card swap with another user
- `accept-trade` - Accept an incoming trade offer
- `reject-trade` - Decline a trade offer
- `cancel-trade` - Cancel your outgoing trade offer

### Read-Only Queries
- `get-card` - Retrieve card details
- `get-card-owner` - Get the current owner of a card
- `get-listing` - View listing information
- `get-trade-offer` - Check trade offer status
- `get-user-card-count` - Count cards owned by a user
- `is-card-owner` - Verify card ownership
- `get-platform-fee` - View current fee percentage
- `calculate-fee` - Calculate fee for a given amount

### Admin
- `update-platform-fee` - Modify platform fee (owner only, max 10%)

## Data Structures

### Card
```clarity
{
  owner: principal,
  name: (string-ascii 50),
  rarity: (string-ascii 20),
  edition: uint,
  created-at: uint,
  metadata-uri: (string-ascii 256)
}
```

### Listing
```clarity
{
  seller: principal,
  price: uint,
  listed-at: uint
}
```

### Trade Offer
```clarity
{
  initiator: principal,
  recipient: principal,
  offered-card: uint,
  requested-card: uint,
  status: (string-ascii 10),
  expires-at: uint,
  created-at: uint
}
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR_UNAUTHORIZED` | Caller lacks permission |
| u101 | `ERR_NOT_FOUND` | Card or resource doesn't exist |
| u102 | `ERR_ALREADY_EXISTS` | Duplicate listing or conflict |
| u103 | `ERR_INVALID_PARAMS` | Invalid input parameters |
| u104 | `ERR_INSUFFICIENT_BALANCE` | Not enough STX balance |
| u105 | `ERR_NOT_FOR_SALE` | Card is not listed |
| u106 | `ERR_INVALID_PRICE` | Price must be greater than zero |
| u107 | `ERR_TRADE_EXPIRED` | Trade offer has expired |
| u108 | `ERR_TRADE_NOT_PENDING` | Trade is not in pending status |
| u109 | `ERR_TRANSFER_FAILED` | Card transfer operation failed |

## Usage Examples

### Mint a New Card
```clarity
(contract-call? .card-vault mint-card 
  "Golden Dragon" 
  "Legendary" 
  u1 
  "ipfs://QmXxx..."
)
```

### List Card for Sale
```clarity
(contract-call? .card-vault list-card-for-sale u0 u1000000) ;; 1 STX
```

### Create Trade Offer
```clarity
(contract-call? .card-vault create-trade-offer 
  'SP2... 
  u0      ;; your card
  u5      ;; their card
  u144    ;; expires in ~144 blocks (~24 hours)
)
```

## Security Considerations

- Only card owners can list, transfer, trade, or burn their cards
- Listed cards cannot be transferred or included in trades
- Trade offers have mandatory expiration to prevent stale offers
- Platform fee is capped at 10% maximum
- All state changes include ownership verification
