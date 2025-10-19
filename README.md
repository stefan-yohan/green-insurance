# Green Insurance

A parametric insurance smart contract for carbon offset project delivery risks built on the Stacks blockchain using Clarity.

## Overview

Green Insurance provides automated insurance payouts based on verifiable carbon offset project delivery metrics. The contract enables project owners to register carbon offset projects, allows stakeholders to purchase insurance policies against underperformance, and facilitates automated claims processing based on verified carbon credit delivery.

## Features

- **Project Registration**: Register carbon offset projects with target carbon credit goals and timeframes
- **Policy Creation**: Purchase insurance policies with customizable coverage amounts and threshold percentages
- **Oracle Integration**: Trusted oracle updates for verified carbon credit data
- **Automated Payouts**: Proportional claim payouts based on project performance shortfalls
- **Pool-Based Funding**: Insurance pool management with premium collection and payout distribution
- **Access Control**: Role-based permissions for project owners, policy holders, and contract administrators

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity (Version 3)
- **Epoch**: Latest
- **Contract Name**: green-insurance

### Key Components

#### Data Structures

**Projects Map**
- Project ID (unique identifier)
- Owner address
- Project name (max 50 ASCII characters)
- Target carbon credits
- Start/end blocks
- Verified credits (updated by oracle)
- Active status

**Policies Map**
- Policy ID (unique identifier)
- Associated project ID
- Insured party address
- Premium amount
- Coverage amount
- Threshold percentage (minimum delivery to avoid payout)
- Start/end blocks
- Active and claimed status

**Policy Claims Map**
- Claim amount
- Claim block height
- Processing status

#### Error Codes

- `u100` - Owner-only operation
- `u101` - Resource not found
- `u102` - Resource already exists
- `u103` - Insufficient funds in pool
- `u104` - Invalid amount
- `u105` - Policy expired
- `u106` - Policy inactive
- `u107` - Unauthorized access
- `u108` - Claim already processed
- `u109` - Threshold not met (no payout due)
- `u110` - Invalid oracle address

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or later
- [Node.js](https://nodejs.org/) v18 or later (for testing)
- [Stacks CLI](https://docs.stacks.co/docs/blockchain/stacks-cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd green-insurance
```

2. Install dependencies:
```bash
cd green-insurance_contract
npm install
```

3. Verify installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage Examples

### Register a Carbon Offset Project

```clarity
(contract-call? .green-insurance register-project
  "Wind Farm Alpha"
  u100000  ;; Target: 100,000 carbon credits
  u52560   ;; Duration: ~1 year in blocks (10-minute blocks)
)
;; Returns: (ok u1) - Project ID
```

### Create an Insurance Policy

```clarity
(contract-call? .green-insurance create-policy
  u1        ;; Project ID
  u50000    ;; Coverage amount: 50,000 STX
  u5000     ;; Premium: 5,000 STX
  u80       ;; Threshold: 80% (payout if < 80% of target achieved)
  u52560    ;; Duration: ~1 year in blocks
)
;; Returns: (ok u1) - Policy ID
;; Transfers 5,000 STX premium to contract
```

### Update Verified Credits (Oracle Only)

```clarity
(contract-call? .green-insurance update-verified-credits
  u1       ;; Project ID
  u65000   ;; Verified credits: 65,000 (65% of target)
)
;; Returns: (ok true)
```

### Submit Insurance Claim

```clarity
(contract-call? .green-insurance submit-claim
  u1  ;; Policy ID
)
;; Returns: (ok <payout-amount>)
;; Automatically calculates and transfers payout based on shortfall
```

### Query Project Status

```clarity
(contract-call? .green-insurance get-project u1)
;; Returns project details including verified credits
```

### Query Policy Details

```clarity
(contract-call? .green-insurance get-policy u1)
;; Returns policy configuration and status
```

### Check Pool Balance

```clarity
(contract-call? .green-insurance get-pool-balance)
;; Returns current insurance pool balance
```

## Contract Functions Documentation

### Public Functions

#### register-project
**Parameters:**
- `name` (string-ascii 50) - Project name
- `target-carbon-credits` (uint) - Target carbon credits to achieve
- `duration-blocks` (uint) - Project duration in blocks

**Returns:** `(ok project-id)` or error

**Description:** Registers a new carbon offset project with specified targets and timeline.

---

#### create-policy
**Parameters:**
- `project-id` (uint) - ID of the project to insure
- `coverage-amount` (uint) - Maximum payout amount
- `premium` (uint) - Premium payment in microSTX
- `threshold-percentage` (uint) - Minimum delivery percentage (1-100)
- `duration-blocks` (uint) - Policy duration in blocks

**Returns:** `(ok policy-id)` or error

**Description:** Creates an insurance policy by paying a premium. Transfers premium to contract pool.

---

#### update-verified-credits
**Parameters:**
- `project-id` (uint) - Project to update
- `verified-credits` (uint) - Verified carbon credits achieved

**Returns:** `(ok true)` or error

**Access:** Oracle address only

**Description:** Updates the verified carbon credits for a project. Only callable by the designated oracle.

---

#### submit-claim
**Parameters:**
- `policy-id` (uint) - Policy to claim against

**Returns:** `(ok payout-amount)` or error

**Access:** Policy holder only

**Description:** Submits a claim for insurance payout. Automatically calculates payout based on:
- Project achievement percentage vs. threshold
- Proportional payout based on shortfall severity
- Requires project to have reached end-block

**Payout Calculation:**
```
achievement% = (verified-credits / target-credits) * 100
shortfall% = threshold% - achievement%
payout = (coverage * shortfall%) / 100
```

---

#### deactivate-project
**Parameters:**
- `project-id` (uint) - Project to deactivate

**Returns:** `(ok true)` or error

**Access:** Project owner only

**Description:** Deactivates a project, preventing new policies from being created.

---

#### cancel-policy
**Parameters:**
- `policy-id` (uint) - Policy to cancel

**Returns:** `(ok true)` or error

**Access:** Policy holder only

**Description:** Cancels an active policy before expiration. Does not refund premium.

---

#### set-oracle-address
**Parameters:**
- `new-oracle` (principal) - New oracle address

**Returns:** `(ok true)` or error

**Access:** Contract owner only

**Description:** Updates the oracle address authorized to verify carbon credits.

---

#### add-pool-funds
**Parameters:**
- `amount` (uint) - Amount to add in microSTX

**Returns:** `(ok true)` or error

**Access:** Contract owner only

**Description:** Adds funds to the insurance pool to ensure sufficient capital for payouts.

---

### Read-Only Functions

#### get-project
**Parameters:** `project-id` (uint)

**Returns:** Project details or none

---

#### get-policy
**Parameters:** `policy-id` (uint)

**Returns:** Policy details or none

---

#### get-claim
**Parameters:** `policy-id` (uint)

**Returns:** Claim details or none

---

#### get-pool-balance
**Returns:** `(ok balance)`

---

#### get-oracle-address
**Returns:** `(ok oracle-address)`

---

#### get-next-policy-id
**Returns:** `(ok next-id)`

---

#### get-next-project-id
**Returns:** `(ok next-id)`

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
cd green-insurance_contract
clarinet console
```

2. Deploy and interact with contract in the REPL

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Review and configure mainnet settings in `settings/Mainnet.toml`

2. Perform security audit (recommended)

3. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

4. Verify contract on explorer

5. Set oracle address:
```bash
stacks-cli call set-oracle-address <oracle-principal>
```

6. Fund insurance pool:
```bash
stacks-cli call add-pool-funds <amount>
```

## Security Notes

### Access Control

- **Contract Owner**: Can set oracle address and add pool funds
- **Project Owners**: Can deactivate their own projects
- **Oracle**: Can update verified carbon credits
- **Policy Holders**: Can submit claims and cancel their own policies

### Key Security Considerations

1. **Oracle Trust**: The oracle address is a critical trust point. Ensure the oracle is reliable and tamper-proof.

2. **Pool Solvency**: Monitor pool balance to ensure sufficient funds for potential claims. Use `get-pool-balance` regularly.

3. **Premium Pricing**: Premium amounts are set by policy creators. In production, implement actuarial models or minimum premium requirements.

4. **Block Height Dependencies**: Claims can only be submitted after project end-block. Ensure accurate block height tracking.

5. **No Premium Refunds**: Cancelled policies do not refund premiums. This is intentional to prevent gaming the system.

6. **Proportional Payouts**: Payouts are calculated proportionally based on shortfall severity, not all-or-nothing.

7. **Single Claim Only**: Each policy can only be claimed once. The `claimed` flag prevents double-claiming.

8. **STX Transfer Risks**: All STX transfers use the safe `try!` pattern to handle failures gracefully.

### Audit Recommendations

Before mainnet deployment:
- Conduct thorough smart contract audit
- Implement comprehensive test coverage
- Perform stress testing with various scenarios
- Establish oracle reliability and data verification procedures
- Define clear governance procedures for oracle updates
- Implement monitoring and alerting for pool balance
- Consider implementing time-locks for sensitive operations

### Known Limitations

1. **No Premium Refunds**: Policy cancellation does not refund premiums
2. **Oracle Centralization**: Single oracle address creates centralization risk
3. **No Partial Claims**: Claims are one-time, full settlement events
4. **Fixed Threshold**: Policy thresholds cannot be modified after creation
5. **Block-Based Timing**: Uses block heights rather than timestamps

## License

[Specify your license here]

## Contributing

[Specify contribution guidelines here]

## Support

For questions and support, please [specify contact method or issue tracker].
