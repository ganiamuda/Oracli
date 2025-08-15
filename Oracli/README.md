# Oracli 🔮

**A Decentralized Oracle Smart Contract for Stacks Blockchain**

Oracli (Oracle + Clarity) is a robust, decentralized oracle system built on the Stacks blockchain using Clarity smart contracts. It enables reliable price feeds and data aggregation through a network of staked data providers.


## 🎯 Overview

Oracli solves the oracle problem by creating a decentralized network of data providers who stake STX tokens to participate in price feed submissions. The system aggregates multiple price sources to provide reliable, tamper-resistant data for DeFi applications and other smart contracts.

### Key Benefits

- **Decentralized**: No single point of failure
- **Incentive-aligned**: Providers stake tokens for skin in the game
- **Robust**: Built-in validation and aggregation mechanisms
- **Transparent**: All operations are on-chain and verifiable
- **Flexible**: Supports multiple asset types and data feeds

## ✨ Features

### Core Functionality
- **Provider Registration**: Stake-based participation system
- **Price Feed Submission**: Multi-asset price data management
- **Data Aggregation**: Median, average, min/max price calculations
- **Staleness Protection**: Automatic data expiration (24 hours)
- **Deviation Limits**: Maximum 20% price change validation

### Security Features
- **Minimum Stake**: 1 STX required to become a provider
- **Reputation System**: Provider performance tracking
- **Emergency Controls**: Contract pause/resume functionality
- **Input Validation**: Comprehensive parameter checking
- **Slashing Protection**: Stake-based security model

### Governance Features
- **Owner Controls**: Emergency administration functions
- **Provider Management**: Activation/deactivation system
- **Emergency Admin**: Delegatable emergency powers
- **Reputation Updates**: Provider scoring system

## 🏗 Architecture

### Data Structures

```clarity
;; Provider Information
{
    is-active: bool,
    stake-amount: uint,
    reputation-score: uint,
    total-submissions: uint,
    last-update-height: uint
}

;; Price Feed Data
{
    price: uint,
    decimals: uint,
    last-update: uint,
    update-count: uint,
    provider: principal
}

;; Aggregated Price Data
{
    median-price: uint,
    average-price: uint,
    min-price: uint,
    max-price: uint,
    decimals: uint,
    last-aggregation: uint,
    data-sources: uint,
    confidence-score: uint
}
```

### Contract Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `MIN-PROVIDER-STAKE` | 1,000,000 µSTX | Minimum stake required |
| `MAX-DATA-AGE` | 144 blocks | ~24 hours data validity |
| `MAX-DEVIATION` | 2000 basis points | 20% maximum price change |

## 🚀 Getting Started

### Prerequisites

- Stacks wallet with STX tokens
- Access to Stacks testnet/mainnet
- Clarity CLI (for local development)

### Installation

1. **Clone the repository**
```bash
git clone https://github.com/your-org/oracli
cd oracli
```

2. **Install dependencies**
```bash
npm install
```

3. **Set up environment**
```bash
cp .env.example .env
# Edit .env with your configuration
```

### Quick Start

1. **Deploy the contract**
```bash
clarinet deployments apply --network testnet
```

2. **Register as a provider**
```clarity
(contract-call? .oracli register-provider)
```

3. **Submit price data**
```clarity
(contract-call? .oracli submit-price "BTC-USD" u4500000 u2)
```

## 📚 Contract Functions

### Public Functions

#### Provider Management

**`register-provider`**
- Registers caller as data provider
- Requires minimum stake (1 STX)
- Returns: `(response bool uint)`

**`deactivate-provider`**
- Deactivates provider and returns stake
- Can only be called by active providers
- Returns: `(response bool uint)`

#### Price Data Operations

**`submit-price (asset decimals price)`**
- Submits price data for an asset
- Validates price deviation limits
- Parameters:
  - `asset`: Asset symbol (string-ascii 32)
  - `price`: Price value (uint)
  - `decimals`: Decimal places (uint)
- Returns: `(response bool uint)`

**`aggregate-prices (asset)`**
- Aggregates price data from multiple providers
- Calculates median, average, min/max
- Parameters:
  - `asset`: Asset symbol (string-ascii 32)
- Returns: `(response bool uint)`

#### Emergency Functions (Owner Only)

**`emergency-pause`**
- Pauses all contract operations
- Only callable by contract owner
- Returns: `(response bool uint)`

**`resume-contract`**
- Resumes contract operations
- Only callable by contract owner
- Returns: `(response bool uint)`

### Read-Only Functions

**`get-latest-price (asset)`**
- Retrieves current price with staleness check
- Returns price, decimals, timestamp, confidence
- Returns: `(response {price: uint, decimals: uint, timestamp: uint, confidence: uint} uint)`

**`get-provider-info (provider)`**
- Gets provider registration details
- Returns provider status and statistics
- Returns: `(optional {provider-data})`

**`is-valid-provider (provider)`**
- Checks if provider is active with sufficient stake
- Returns: `bool`

## ❌ Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | `ERR-UNAUTHORIZED` | Caller not authorized |
| 101 | `ERR-ALREADY-EXISTS` | Provider already registered |
| 102 | `ERR-NOT-FOUND` | Data not found |
| 103 | `ERR-INVALID-PRICE` | Invalid price value |
| 104 | `ERR-STALE-DATA` | Data too old |
| 105 | `ERR-INSUFFICIENT-STAKE` | Not enough STX staked |
| 106 | `ERR-PROVIDER-NOT-ACTIVE` | Provider not active |
| 107 | `ERR-INVALID-DEVIATION` | Price change too large |

## 🔒 Security Model

### Stake-Based Security
- Providers must stake 1 STX minimum to participate
- Stakes are held in contract during active participation
- Malicious behavior can result in reputation penalties

### Price Validation
- Maximum 20% price deviation from previous submissions
- Staleness protection prevents outdated data usage
- Multi-provider aggregation reduces single points of failure

### Access Controls
- Contract owner has emergency pause/resume powers
- Emergency admin can be delegated specific functions
- Provider-specific functions require active registration

### Best Practices
- Always check data staleness before using prices
- Validate provider reputation scores
- Monitor confidence scores for data quality
- Implement circuit breakers in consuming contracts

## 💡 Usage Examples

### Basic Price Consumption

```clarity
;; Get latest BTC price
(match (contract-call? .oracli get-latest-price "BTC-USD")
    success (let ((price-data (unwrap-panic success)))
        (print {
            btc-price: (get price price-data),
            decimals: (get decimals price-data),
            confidence: (get confidence price-data)
        }))
    error (print "Failed to get price"))
```

### Provider Registration Flow

```clarity
;; 1. Check if already registered
(is-some (contract-call? .oracli get-provider-info tx-sender))

;; 2. Register as provider
(contract-call? .oracli register-provider)

;; 3. Submit price data
(contract-call? .oracli submit-price "ETH-USD" u250000 u2)

;; 4. Trigger aggregation
(contract-call? .oracli aggregate-prices "ETH-USD")
```

### Integration Example

```clarity
(define-public (execute-trade (amount uint))
    (let (
        (btc-price-result (contract-call? .oracli get-latest-price "BTC-USD"))
    )
    (match btc-price-result
        success (let (
            (price-data (unwrap-panic success))
            (btc-price (get price price-data))
            (confidence (get confidence price-data))
        )
        ;; Only execute if confidence is high enough
        (asserts! (>= confidence u90) (err u500))
        ;; Execute trade logic here
        (ok {price: btc-price, amount: amount}))
        
        error (err u404))))
```

## 🧪 Testing

### Local Testing with Clarinet

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/oracli_test.ts

# Check syntax
clarinet check
```

### Test Coverage

The test suite covers:
- Provider registration and deactivation
- Price submission and validation
- Data aggregation algorithms
- Error handling scenarios
- Emergency functions
- Edge cases and boundary conditions

### Manual Testing

```bash
# Deploy to testnet
clarinet deployments apply --network testnet

# Interact with contract
clarinet console --network testnet
```

## 🚀 Deployment

### Testnet Deployment

1. **Configure deployment**
```toml
# deployments/testnet.yaml
network: testnet
stacks-node: "https://api.testnet.stacks.co"
accounts:
  deployer:
    mnemonic: "your mnemonic here"
    balance: 100000000
```

2. **Deploy contract**
```bash
clarinet deployments apply --network testnet
```

### Mainnet Deployment

1. **Security audit** (recommended)
2. **Configure mainnet settings**
3. **Deploy with sufficient gas**
4. **Verify contract deployment**

### Post-Deployment

1. **Initialize contract owner**
2. **Register initial providers**
3. **Submit initial price feeds**
4. **Monitor contract health**

## 🤝 Contributing

We welcome contributions! Please follow these guidelines:

### Development Process

1. **Fork the repository**
2. **Create feature branch**
```bash
git checkout -b feature/amazing-feature
```
3. **Make changes with tests**
4. **Submit pull request**

### Code Standards

- Follow Clarity best practices
- Include comprehensive tests
- Document all public functions
- Use meaningful variable names
- Add error handling for all edge cases

### Testing Requirements

- All new features must have tests
- Maintain >90% test coverage
- Include integration tests
- Test error conditions
