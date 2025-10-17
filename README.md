
A transparent blockchain-based equity crowdfunding platform built on Stacks, enabling startups to raise capital through tokenized equity offerings while providing investors with secure, transparent access to early-stage investment opportunities.

## Overview

StartFund revolutionizes startup funding by leveraging blockchain technology to create a transparent, secure, and efficient crowdfunding ecosystem. The platform tokenizes equity shares, enabling fractional ownership, automated dividend distribution, and transparent governance for both startups and investors.

## Key Features

### For Startups
- **Tokenized Equity Raises**: Create funding campaigns with tokenized equity shares
- **Transparent Fundraising**: All investments and fund usage tracked on-chain
- **Flexible Campaign Terms**: Set funding goals, equity percentages, and campaign duration
- **Automated Fund Management**: Smart contract-based fund collection and distribution
- **Investor Communication**: Direct communication with verified investors
- **Milestone Tracking**: Document and verify business milestones

### For Investors
- **KYC Verification**: Secure investor verification and compliance
- **Fractional Ownership**: Invest small amounts for fractional equity stakes
- **Automated Dividends**: Receive dividend payments automatically via smart contracts
- **Portfolio Tracking**: Monitor all investments and returns in one place
- **Secondary Market**: Trade tokenized equity shares (future feature)
- **Governance Rights**: Vote on major company decisions based on ownership

### Smart Contracts
1. **startup-funding.clar**: Main funding contract handling campaigns, investments, and equity distribution
2. **investor-registry.clar**: Manages investor verification, portfolio tracking, and dividend distribution

## How It Works

### For Startups
1. **Campaign Creation**: Register startup and create funding campaign
2. **Set Terms**: Define funding goal, equity percentage, minimum investment, and duration
3. **Launch Campaign**: Make campaign public for investor discovery
4. **Receive Investments**: Accept STX payments in exchange for equity tokens
5. **Reach Goal**: Campaign succeeds when funding goal is met within timeframe
6. **Fund Utilization**: Use raised funds for business growth
7. **Distribute Returns**: Pay dividends to token holders based on ownership percentage

### For Investors
1. **KYC Verification**: Complete identity verification process
2. **Browse Campaigns**: Discover and research startup funding opportunities
3. **Due Diligence**: Review business plans, financials, and team information
4. **Invest**: Send STX to receive tokenized equity shares
5. **Monitor Performance**: Track startup progress and portfolio value
6. **Receive Returns**: Automatically receive dividend payments
7. **Exercise Rights**: Vote on major decisions and access information

## Contract Architecture

### Startup Funding Contract
- Campaign creation and management
- Investment processing and escrow
- Equity token issuance and tracking  
- Milestone verification and reporting
- Fund release and distribution
- Campaign success/failure handling

### Investor Registry Contract
- KYC verification and compliance
- Investment portfolio management
- Dividend calculation and distribution
- Investor communication and notifications
- Governance voting mechanisms
- Secondary market preparation

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet (Leather, Xverse, etc.)
- STX tokens for investments
- Basic understanding of blockchain and equity investing

### Installation

```bash
git clone <repository-url>
cd startfund
clarinet check
clarinet test
```

### Usage Examples

#### Create Funding Campaign (Startup)
```clarity
(contract-call? .startup-funding create-campaign 
    "TechStartup Inc"
    "Revolutionary AI-powered productivity platform"
    u10000000000     ;; 10,000 STX funding goal
    u1000           ;; 10% equity offered  
    u100000         ;; 0.1 STX minimum investment
    u8640)          ;; 60 days campaign duration
```

#### Invest in Campaign (Investor)
```clarity
(contract-call? .startup-funding invest-in-campaign 
    u1              ;; Campaign ID
    u1000000)       ;; 1 STX investment
```

#### Verify Investor KYC
```clarity
(contract-call? .investor-registry complete-kyc
    "John Doe"
    "john@example.com"
    "Verified by StartFund KYC"
    true)           ;; Accredited investor status
```

#### Distribute Dividends (Startup)
```clarity
(contract-call? .investor-registry distribute-dividends
    u1              ;; Campaign ID
    u5000000)       ;; 5 STX total dividend pool
```

## Contract Functions

### Startup Funding Contract

#### Public Functions
- `create-campaign(name, description, goal, equity-percent, min-investment, duration)`: Create new funding campaign
- `invest-in-campaign(campaign-id, amount)`: Invest STX in exchange for equity tokens
- `finalize-campaign(campaign-id)`: Complete successful campaign and distribute tokens
- `cancel-campaign(campaign-id)`: Cancel campaign and refund investors
- `withdraw-funds(campaign-id, amount)`: Withdraw raised funds (startup only)
- `report-milestone(campaign-id, milestone-description)`: Report business milestone

#### Read-Only Functions
- `get-campaign(campaign-id)`: Get campaign details
- `get-investment(campaign-id, investor)`: Get specific investment details
- `get-campaign-stats(campaign-id)`: Get campaign statistics
- `calculate-equity-tokens(campaign-id, investment-amount)`: Calculate tokens for investment
- `get-startup-campaigns(startup)`: Get campaigns created by startup

### Investor Registry Contract

#### Public Functions
- `register-investor(name, email)`: Register as platform investor
- `complete-kyc(name, email, verification-data, accredited)`: Complete KYC verification
- `update-investor-profile(bio, investment-focus)`: Update investor profile
- `distribute-dividends(campaign-id, total-amount)`: Distribute dividends to token holders
- `claim-dividends(campaign-id)`: Claim pending dividend payments
- `vote-on-proposal(campaign-id, proposal-id, vote)`: Vote on governance proposals

#### Read-Only Functions
- `get-investor(investor)`: Get investor profile and verification status
- `get-investment-portfolio(investor)`: Get investor's complete portfolio
- `get-pending-dividends(investor, campaign-id)`: Get pending dividend amount
- `calculate-dividend-share(campaign-id, investor)`: Calculate investor's dividend share
- `get-governance-power(investor, campaign-id)`: Get voting power for campaign

## Data Structures

### Funding Campaign
```clarity
{
    id: uint,
    startup: principal,
    name: (string-utf8 100),
    description: (string-utf8 500),
    funding-goal: uint,
    raised-amount: uint,
    equity-percent: uint,
    min-investment: uint,
    max-investment: uint,
    campaign-start: uint,
    campaign-end: uint,
    status: (string-ascii 20),
    total-investors: uint,
    tokens-issued: uint,
    funds-withdrawn: uint
}
```

### Investment Record
```clarity
{
    investor: principal,
    amount-invested: uint,
    tokens-received: uint,
    investment-date: uint,
    dividend-claimed: uint,
    active: bool
}
```

### Investor Profile
```clarity
{
    name: (string-utf8 100),
    email: (string-utf8 100),
    kyc-verified: bool,
    accredited-investor: bool,
    total-invested: uint,
    active-investments: uint,
    total-dividends: uint,
    registration-date: uint,
    bio: (string-utf8 300),
    investment-focus: (string-utf8 200)
}
```

## Tokenomics

### Equity Tokens
- **Representation**: 1 token = 1 basis point (0.01%) of equity
- **Distribution**: Proportional to investment amount and campaign terms
- **Rights**: Dividend claims, governance voting, information access
- **Transferability**: Initially non-transferable, future secondary market planned

### Platform Economics
- **Startup Fee**: 2% of funds raised (paid from successful campaigns)
- **Investor Fee**: 1% annual management fee on token holdings
- **Transaction Fee**: 0.1% on secondary market trades (future)
- **KYC Fee**: One-time $50 verification fee (in STX)

## Compliance & Legal

### Regulatory Compliance
- **KYC/AML**: Mandatory investor verification
- **Accredited Investors**: Special status and higher investment limits
- **Securities Law**: Compliance with applicable securities regulations
- **Reporting**: Automated compliance reporting and record keeping
- **Geographic Restrictions**: Configurable by jurisdiction

### Risk Management
- **Investment Limits**: Maximum investment amounts per investor
- **Diversification Requirements**: Limits on concentration in single startup
- **Cooling-off Periods**: Time delays for certain actions
- **Dispute Resolution**: Structured process for handling conflicts

## Security Features

- **Multi-signature Controls**: Critical functions require multiple approvals
- **Time-locked Operations**: Major changes have mandatory delay periods
- **Emergency Pause**: Circuit breaker for emergency situations
- **Audit Trail**: Complete transaction history and audit logging
- **Access Controls**: Role-based permissions and authorization
- **Fund Escrow**: Investor funds held securely until campaign completion

## Roadmap

### Phase 1 (Current)
- [x] Core funding campaign functionality
- [x] Investor registry and KYC system
- [x] Basic dividend distribution
- [x] Campaign management tools

### Phase 2
- [ ] Advanced governance mechanisms
- [ ] Secondary market for equity tokens
- [ ] Mobile app for investors and startups
- [ ] Integration with traditional banking

### Phase 3
- [ ] Cross-chain compatibility
- [ ] AI-powered startup scoring
- [ ] Institutional investor features
- [ ] Regulatory compliance automation

### Phase 4
- [ ] Global expansion and localization
- [ ] Advanced analytics and reporting
- [ ] Partnership with traditional VCs
- [ ] IPO transition mechanisms

## Testing

Run the test suite:
```bash
clarinet test
```

Test individual contracts:
```bash
clarinet check contracts/startup-funding.clar
clarinet check contracts/investor-registry.clar
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Implement changes with tests
4. Submit pull request with detailed description
5. Ensure all tests pass and documentation is updated

## Legal Disclaimer

**Important**: StartFund is an experimental platform for demonstration purposes. This is not investment advice. Cryptocurrency and equity investments carry significant risks including total loss of capital. All participants must comply with applicable securities laws and regulations in their jurisdiction. Consult with qualified financial and legal advisors before participating in any crowdfunding activities.

## License

This project is licensed under the MIT License - see LICENSE file for details.

## Support

- **Documentation**: Comprehensive guides and API documentation
- **Community**: Discord server for discussions and support
- **Email**: support@startfund.io
- **Bug Reports**: GitHub Issues

---

Built with 💼 for the startup ecosystem on Stacks blockchain using Clarity smart contracts.

*Democratizing startup funding through blockchain technology.*