
RentSafe is a decentralized rental escrow system built on the Stacks blockchain using Clarity smart contracts. This platform facilitates secure, transparent rental agreements between property owners and tenants, eliminating the need for traditional intermediaries while providing automated dispute resolution and payment management.

## Overview

RentSafe automates the entire rental lifecycle—from security deposit management to monthly rent payments, lease enforcement, and property handover. The smart contract acts as a neutral escrow agent, holding funds securely and releasing them according to predefined lease terms or arbitration outcomes.

## Core Features

### Lease Management
- Property owners can initialize rental agreements with customizable terms
- Define monthly rent amounts, security deposits, and lease durations
- Automatic lease status tracking (active, expired, terminated)
- Support for lease renewals and extensions

### Payment Processing
- Tenants deposit rent payments into escrow
- Automated release of funds to landlords upon payment confirmation
- Security deposit handling with return mechanisms
- Payment history tracking for all transactions

### Dispute Resolution
- Built-in arbitration system for landlord-tenant conflicts
- Third-party arbitrator assignment capability
- Evidence submission and review process
- Fair fund distribution based on arbitration decisions

### Security Deposit Management
- Secure holding of security deposits in escrow
- Damage claim submission by landlords
- Tenant challenge mechanisms for disputed claims
- Automated refund processing upon lease completion

## Technical Architecture

The RentSafe contract is built entirely in Clarity and follows these principles:
- **No external dependencies**: Self-contained logic without cross-contract calls
- **State integrity**: All lease and payment data stored on-chain
- **Access control**: Role-based permissions for landlords, tenants, and arbitrators
- **Transparency**: Complete audit trail of all transactions and state changes

## Smart Contract Functions

### Administrative Functions
- `initialize-lease`: Create new rental agreements
- `activate-lease`: Begin the rental period
- `terminate-lease`: End lease agreement early
- `extend-lease`: Prolong rental period

### Payment Functions
- `deposit-rent`: Tenant submits monthly payment
- `release-payment`: Transfer approved rent to landlord
- `deposit-security`: Initial security deposit placement
- `claim-security-deposit`: Landlord requests damage compensation
- `return-security-deposit`: Refund remaining security funds

### Dispute Functions
- `initiate-dispute`: Start arbitration process
- `assign-arbitrator`: Designate neutral third party
- `submit-evidence`: Add supporting documentation
- `resolve-dispute`: Arbitrator decision implementation

### Query Functions
- `get-lease-details`: Retrieve lease information
- `get-payment-status`: Check payment records
- `get-dispute-info`: View arbitration status
- `verify-participant`: Confirm user roles

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity and Stacks blockchain

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd rent-safe

# Install dependencies
npm install

# Verify contract syntax
clarinet check
```

### Running Tests

```bash
# Execute all test suites
npm test

# Check contract validity
clarinet check
```

## Usage Example

1. **Landlord initializes lease**:
   ```clarity
   (initialize-lease tenant-principal u1000 u100 u12)
   ```

2. **Tenant deposits security**:
   ```clarity
   (deposit-security lease-id u100)
   ```

3. **Lease activation**:
   ```clarity
   (activate-lease lease-id)
   ```

4. **Monthly rent payment**:
   ```clarity
   (deposit-rent lease-id u1000)
   ```

5. **Payment release to landlord**:
   ```clarity
   (release-payment lease-id)
   ```

## Security Considerations

- All fund transfers are atomic and verifiable on-chain
- Role-based access prevents unauthorized actions
- Security deposits are locked until lease completion or dispute resolution
- Arbitrators cannot be lease participants
- All state changes emit events for transparency

## Project Structure

```
rent-safe/
├── contracts/
│   └── rent-safe.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## Configuration

The project includes configuration for multiple networks:
- **Devnet**: Local development and testing
- **Testnet**: Public test environment
- **Mainnet**: Production deployment

## Contributing

This is a demonstration project showcasing Clarity smart contract development for real estate rental management. Contributions and feedback are welcome.

## License

MIT License - See LICENSE file for details

## Support

For questions or issues, please open a GitHub issue or contact the development team.

## Roadmap

- [ ] Multi-property support for landlord portfolios
- [ ] Automated recurring payments
- [ ] Integration with property management platforms
- [ ] Enhanced dispute resolution with decentralized arbitration pools
- [ ] Mobile application for tenant and landlord interaction

---

Built with Clarity on Stacks blockchain | Powered by Clarinet
