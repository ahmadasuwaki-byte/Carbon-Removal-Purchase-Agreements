## Overview

This PR introduces a comprehensive smart contract system for Carbon Removal Purchase Agreements (CRPA) on the Stacks blockchain. The implementation provides a trustless, transparent framework for managing forward contracts in carbon removal markets with built-in verification, milestone-based escrow, and default resolution mechanisms.

## Contracts Implemented

### 1. crpa-escrow (337 lines)
**Milestone-based escrow with deliverables and timeouts**

Core functionality:
- Agreement creation with configurable milestones and timeout parameters
- Secure fund locking with STX transfers to contract
- Milestone definition with deliverables and deadline tracking
- Seller delivery marking and buyer verification workflow
- Automated fund releases upon milestone completion
- Timeout-based refund mechanisms for buyer protection
- Agreement cancellation with automatic refunds

Key features:
- Supports multiple milestones per agreement
- Tracks completion status and released funds
- Prevents unauthorized access with buyer/seller validation
- Implements comprehensive error handling

### 2. mrv-attestation (383 lines)
**Verifier attestations for permanence, leakage, and additionality**

Core functionality:
- Verifier registration and lifecycle management (activation/deactivation)
- Three attestation types: permanence, leakage, additionality
- Multi-verifier consensus mechanism with configurable thresholds
- Confidence scoring (0-100) for attestations
- Evidence recording with on-chain storage
- Reputation score tracking for verifiers
- Comprehensive attestation summary queries

Key features:
- Prevents duplicate attestations from same verifier
- Automated consensus detection
- Flexible threshold configuration
- Full transparency with all attestations on-chain

### 3. delivery-defaults (436 lines)
**Default resolution, slashing, and buyer reimbursement**

Core functionality:
- Default declaration with four types: delivery-failure, quality-failure, verification-failure, fraud
- Investigation workflow with status tracking
- Automated penalty calculation based on configurable rates
- Slashing pool management for defaulting parties
- Reimbursement claim processing for non-defaulting parties
- Dispute filing and resolution mechanisms
- Multi-stage default resolution process

Key features:
- Configurable penalty rates (default 20%)
- Comprehensive evidence recording
- Dispute appeals with counter-evidence
- Owner-controlled resolution process
- Slashing and reimbursement tracking

## Technical Highlights

- **100% Clarity Native**: All contracts use only Clarity built-in functions
- **No Cross-Contract Calls**: Each contract operates independently
- **No Trait Usage**: Simplified architecture without trait dependencies
- **Type Safety**: Comprehensive use of Clarity's type system
- **Access Control**: Principal-based authorization throughout
- **State Management**: Efficient use of maps and data variables
- **Error Handling**: Descriptive error codes for all failure scenarios

## Security Considerations

1. **Authorization Checks**: All state-changing operations verify caller identity
2. **Fund Safety**: STX transfers use built-in `stx-transfer?` with proper error handling
3. **Double-Spend Prevention**: Status flags prevent duplicate operations
4. **Timeout Protection**: Block-height based timeouts prevent indefinite locks
5. **Consensus Requirements**: Multi-verifier attestations reduce single-point-of-failure risks

## Testing & Validation

- All contracts pass `clarinet check` with only minor warnings for unchecked input data
- Test scaffolding created for all three contracts
- Ready for comprehensive unit testing with Clarinet SDK

## Use Cases

This system enables:
- **Carbon Credit Buyers**: Forward purchase agreements with delivery guarantees
- **Project Developers**: Access to capital with milestone-based payments
- **Verifiers**: Monetization of MRV services with reputation tracking
- **Market Operators**: Transparent, automated carbon removal marketplaces

## Future Enhancements

Potential additions include:
- Integration with external price oracles
- Multi-token support (SIP-010 fungible tokens)
- Enhanced dispute arbitration mechanisms
- Cross-contract event notifications
- Batch operations for efficiency

## Files Changed

- `contracts/crpa-escrow.clar` - New file (337 lines)
- `contracts/mrv-attestation.clar` - New file (383 lines)
- `contracts/delivery-defaults.clar` - New file (436 lines)
- `tests/crpa-escrow.test.ts` - New file
- `tests/mrv-attestation.test.ts` - New file
- `tests/delivery-defaults.test.ts` - New file
- `Clarinet.toml` - Updated with contract configurations

## Line Count Summary

- **crpa-escrow**: 337 lines
- **mrv-attestation**: 383 lines  
- **delivery-defaults**: 436 lines
- **Total**: 1,156 lines of Clarity code

## Deployment Notes

All contracts are ready for deployment to:
- Devnet (for testing)
- Testnet (for integration testing)
- Mainnet (production-ready after audits)

Configuration files included for all networks in `settings/` directory.
