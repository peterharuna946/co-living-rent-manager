
A blockchain-based solution for managing shared housing rent payments through pooled contributions.

## Overview

This system enables multiple tenants living together to contribute their portion of rent into a transparent, auditable smart contract. The contract handles individual contributions, tracks payment status, manages deadlines, and facilitates landlord withdrawals once all tenants have paid their share.

## Core Features

### Tenant Management
- Property managers can register tenants with specific rent obligations
- Each tenant is assigned a unique share amount
- Track active and inactive tenant status
- View individual contribution history

### Pooled Payment System
- Tenants contribute their portion directly to the contract
- All payments are recorded with timestamps
- Real-time tracking of total collected amounts
- Automatic verification of payment completeness

### Rental Period Management
- Define billing cycles with start and end dates
- Set monthly rent amounts per property
- Track payment deadlines
- Automatic period transitions

### Landlord Withdrawals
- Landlords can withdraw funds only when all tenants have paid
- Built-in security checks prevent premature withdrawals
- Withdrawal history maintained for transparency
- Emergency override capabilities for property managers

### Transparency & Auditing
- All transactions are permanently recorded
- Query individual tenant payment history
- View property-level statistics
- Check real-time payment status for any period

## Technical Architecture

### Data Structures

**Properties**
- Monthly rent amount
- Current billing period
- Total collected funds
- Payment deadline
- Landlord principal address

**Tenants**
- Associated property
- Individual rent share
- Active status
- Total contributions to date

**Payment Records**
- Tenant identifier
- Property identifier
- Amount contributed
- Block height timestamp
- Billing period reference

### Security Features

- Role-based access control (property managers vs tenants)
- Payment verification before withdrawals
- Overflow protection on financial calculations
- Duplicate payment prevention
- Unauthorized access prevention

## Usage Workflow

1. **Property Setup**: Manager registers a new property with total monthly rent and landlord address
2. **Tenant Onboarding**: Manager adds tenants with their respective rent shares
3. **Payment Period**: Tenants submit their portions before the deadline
4. **Verification**: System automatically tracks when all shares are received
5. **Withdrawal**: Landlord collects the full month's rent
6. **New Cycle**: Process repeats for the next billing period

## Smart Contract Functions

### Administrative
- `register-property`: Set up a new rental property
- `add-tenant`: Register a tenant with their rent obligation
- `remove-tenant`: Deactivate a tenant
- `update-rent-amount`: Modify monthly rent for a property
- `set-payment-deadline`: Establish payment due dates

### Tenant Operations
- `contribute-rent`: Submit individual rent portion
- `get-my-balance`: Check personal contribution status
- `get-my-payment-history`: View past payments

### Landlord Operations
- `withdraw-rent`: Collect full rent after all payments received
- `check-payment-status`: Verify if period is fully paid

### Query Functions
- `get-property-details`: Retrieve property information
- `get-tenant-info`: Access tenant data
- `get-total-collected`: View current period collections
- `get-payment-record`: Look up specific transactions

## Benefits

**For Tenants**
- Clear visibility into who has paid
- Immutable payment proof
- Fair cost distribution
- No disputes over contributions

**For Landlords**
- Guaranteed full payment before withdrawal
- Reduced collection overhead
- Automated verification
- Complete payment history

**For Property Managers**
- Simplified rent tracking
- Reduced administrative work
- Transparent operations
- Easy tenant management

## Development

Built with Clarity smart contract language for Stacks blockchain.

### Requirements
- Clarinet CLI
- Node.js and npm

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
Configure network settings in `settings/` directory, then deploy via Clarinet.

## License

MIT
