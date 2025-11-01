# Carbon Removal Purchase Agreements (CRPA)

A decentralized smart contract system for managing forward contracts in carbon removal markets with built-in verification, milestone-based escrow, and default resolution mechanisms.

## Overview

Carbon Removal Purchase Agreements enable transparent, trustless transactions between carbon removal project developers and buyers. This system ensures accountability through milestone-based payments, third-party verification, and automated default handling.

## System Architecture

The CRPA system consists of three core smart contracts that work together to facilitate secure carbon removal transactions:

### 1. crpa-escrow
Manages milestone-based escrow for carbon removal agreements. Handles:
- Escrow creation with defined milestones and deliverables
- Funds locking between buyers and sellers
- Milestone completion tracking
- Time-based deliverable timeouts
- Conditional fund releases upon verification

### 2. mrv-attestation
Provides Monitoring, Reporting, and Verification (MRV) oracle functionality. Enables:
- Verifier registration and management
- Attestations for permanence (carbon storage duration)
- Leakage verification (ensuring no emissions displacement)
- Additionality confirmation (proving project wouldn't exist without carbon credits)
- Multi-verifier consensus mechanisms

### 3. delivery-defaults
Handles default scenarios and resolution mechanisms. Implements:
- Default detection and declaration
- Slashing of non-performing parties
- Buyer reimbursement processes
- Dispute resolution workflows
- Penalty distribution logic

## Use Cases

- **Carbon Credit Buyers**: Secure forward contracts with verified carbon removal projects
- **Project Developers**: Access upfront capital with milestone-based payment releases
- **Verifiers**: Provide attestation services for project milestones
- **Market Operators**: Facilitate transparent carbon removal marketplaces

## Key Features

- **Milestone-Based Payments**: Funds released incrementally as project milestones are achieved
- **Independent Verification**: Third-party MRV attestations ensure project integrity
- **Automated Default Handling**: Smart contract-based resolution reduces disputes
- **Transparency**: All transactions and attestations recorded on-chain
- **No Cross-Contract Dependencies**: Each contract operates independently for maximum reliability

## Technical Specifications

- **Language**: Clarity (Stacks blockchain)
- **No Traits**: Simplified contract architecture without trait implementations
- **No Cross-Contract Calls**: Fully independent contract design
- **Data Types**: Utilizes Clarity native types (uint, principal, string-ascii, bool, etc.)

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/ahmadasuwaki-byte/Carbon-Removal-Purchase-Agreements.git

# Navigate to project directory
cd Carbon-Removal-Purchase-Agreements

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Contract Interactions

### Creating an Escrow Agreement
```clarity
(contract-call? .crpa-escrow create-agreement 
  seller-principal 
  amount 
  milestone-count 
  timeout-blocks)
```

### Submitting MRV Attestation
```clarity
(contract-call? .mrv-attestation submit-attestation 
  agreement-id 
  milestone-id 
  attestation-type 
  verification-result)
```

### Declaring Default
```clarity
(contract-call? .delivery-defaults declare-default 
  agreement-id 
  reason 
  evidence)
```

## Security Considerations

- All state changes require proper authorization checks
- Funds remain locked until verification criteria met
- Multi-signature requirements for critical operations
- Timeout mechanisms prevent indefinite fund locks

## Development Roadmap

- [x] Core escrow functionality
- [x] MRV attestation system
- [x] Default resolution mechanism
- [ ] Integration with external oracles
- [ ] Enhanced dispute resolution
- [ ] Multi-token support

## Contributing

Contributions are welcome! Please follow standard Git workflows and ensure all contracts pass `clarinet check` before submitting pull requests.

## License

MIT License

## Contact

For questions or support, please open an issue on GitHub.

---

**Note**: This is a demonstration system for educational purposes. Conduct thorough security audits before deploying to production environments.
