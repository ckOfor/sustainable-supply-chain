# Sustainable Supply Chain Smart Contracts

A decentralized supply chain transparency and sustainability platform built on the Stacks blockchain using Clarity smart contracts. This system provides end-to-end traceability, environmental impact tracking, and product authenticity verification for sustainable commerce.

## 🌱 Overview

The Sustainable Supply Chain project consists of three interconnected smart contracts that work together to create a comprehensive supply chain management system:

1. **Product Authenticity Contract** - Anti-counterfeiting and product verification
2. **Environmental Impact Tracking Contract** - Carbon footprint and sustainability metrics
3. **Supply Chain Traceability Contract** - End-to-end product journey tracking

## 🏗️ Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│   Product       │    │  Environmental  │    │  Supply Chain   │
│  Authenticity   │    │     Impact      │    │  Traceability   │
│   Contract      │    │   Tracking      │    │   Contract      │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 │
                         ┌───────▼───────┐
                         │   Stacks      │
                         │  Blockchain   │
                         └───────────────┘
```

## ✨ Features

### Product Authenticity & Anti-Counterfeiting
- Unique product ID registration system
- Manufacturer-only minting controls
- Tamper-proof verification system
- Real-time authenticity checks
- Audit trail for all verifications

### Environmental Impact Tracking
- Carbon footprint measurement per product
- Water usage tracking
- Energy consumption monitoring
- Sustainability score calculation
- Aggregated environmental reporting

### Supply Chain Traceability
- Complete product journey mapping
- Multi-stakeholder checkpoint system
- Timestamp and location verification
- Access-controlled data entry
- Transparent history retrieval

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) 2.8.0+
- [Node.js](https://nodejs.org/) 18+
- [Git](https://git-scm.com/)

### Installation

1. Clone the repository:
```bash
git clone https://github.com/ckOfor/sustainable-supply-chain.git
cd sustainable-supply-chain
```

2. Install dependencies:
```bash
npm install
```

3. Verify contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

### Development Setup

1. Create a new contract:
```bash
clarinet contract new my-contract
```

2. Check all contracts:
```bash
clarinet check
```

3. Run the development console:
```bash
clarinet console
```

## 📋 Contract APIs

### Product Authenticity Contract
- `register-product` - Register a new authentic product
- `verify-authenticity` - Verify if a product is authentic
- `get-product-info` - Retrieve product details
- `transfer-ownership` - Transfer product ownership

### Environmental Impact Contract
- `record-impact` - Record environmental metrics
- `get-product-impact` - Retrieve impact data for a product
- `calculate-total-footprint` - Calculate aggregate environmental impact
- `update-sustainability-score` - Update product sustainability rating

### Supply Chain Traceability Contract
- `add-checkpoint` - Add a new supply chain checkpoint
- `get-product-journey` - Retrieve complete product journey
- `verify-checkpoint` - Verify checkpoint authenticity
- `get-current-location` - Get current product location

## 🧪 Testing

Run the comprehensive test suite:

```bash
# Check syntax
clarinet check

# Run all tests
clarinet test

# Run specific test file
clarinet test tests/product-authenticity_test.ts
```

## 🛠️ Build and Deploy

### Local Development
```bash
clarinet console
```

### Testnet Deployment
```bash
clarinet integrate
```

### Mainnet Deployment
```bash
clarinet deploy --network mainnet
```

## 📊 Usage Examples

### Registering a Product
```clarity
(contract-call? .product-authenticity register-product 
  "PROD-001" 
  "Organic Cotton T-Shirt" 
  "EcoFashion Inc")
```

### Recording Environmental Impact
```clarity
(contract-call? .environmental-impact record-impact 
  "PROD-001" 
  u250    ;; carbon footprint (kg CO2)
  u15000  ;; water usage (liters)
  u75)    ;; energy consumption (kWh)
```

### Adding Supply Chain Checkpoint
```clarity
(contract-call? .supply-chain-traceability add-checkpoint 
  "PROD-001" 
  "Manufacturing Facility - Mumbai"
  block-height)
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Code Standards
- Follow Clarity best practices
- Include comprehensive tests
- Document all public functions
- Maintain code coverage above 80%
- Use descriptive variable names

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity)
- [Clarinet Documentation](https://docs.hiro.so/clarinet)

## 🆘 Support

For support and questions:
- Create an [issue](https://github.com/ckOfor/sustainable-supply-chain/issues)
- Join our [Discord community](https://discord.gg/stacks)
- Follow [@HiroSystems](https://twitter.com/HiroSystems) on Twitter

---

**Building a transparent and sustainable future, one block at a time.** 🌍
