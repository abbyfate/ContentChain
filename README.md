# ContentChain

A decentralized policy governance protocol for social network infrastructure built on the Stacks blockchain using Clarity smart contracts.

## Overview

ContentChain is a governance contract that enables stakeholders to propose, vote on, and execute policy changes for content moderation and network rules in a decentralized manner. The protocol uses a stake-weighted voting system where participants lock STX tokens to gain voting power proportional to their stake.

## Features

- **Stake-Based Governance**: Stakeholders register by staking STX tokens, gaining voting power proportional to their stake
- **Proposal System**: Create policy proposals with titles, descriptions, and policy types
- **Democratic Voting**: Weighted voting system based on staked amounts
- **Quorum Requirements**: 30% quorum threshold ensures sufficient participation
- **Time-Bound Proposals**: Voting periods last approximately 1 week (1008 blocks)
- **Policy Execution**: Automatically execute and store approved policies on-chain
- **Transparent Tracking**: Track all proposals, votes, and policy changes immutably
- **Stake Management**: Register, increase, and withdraw stakes with safety checks

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity
- **Contract Version**: 1.0.0

### Governance Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Minimum Proposal Stake | 1,000,000 micro-STX | Minimum stake required to create proposals |
| Voting Period | 1008 blocks | Approximately 1 week at ~10 min/block |
| Quorum Percentage | 30% | Minimum participation required for validity |

### Data Structures

**Proposals**
- Proposer address
- Title (max 100 ASCII characters)
- Description (max 500 UTF-8 characters)
- Policy type (max 50 ASCII characters)
- Creation and expiration timestamps
- Vote tallies (yes/no votes)
- Execution and pass status

**Stakeholders**
- Stake amount in micro-STX
- Last update block height

**Votes**
- Vote choice (yes/no)
- Voting stake amount

**Policies**
- Policy content (max 1000 UTF-8 characters)
- Approval block height
- Associated proposal ID

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development environment
- [Node.js](https://nodejs.org/) (v18 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) - For mainnet/testnet interactions

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ContentChain
```

2. Install dependencies:
```bash
cd ContentChain_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage:
```bash
npm run test:report
```

5. Watch mode for development:
```bash
npm run test:watch
```

## Usage Examples

### Register as a Stakeholder

Register by staking STX tokens to gain voting power:

```clarity
(contract-call? .ContentChain register-stakeholder u5000000)
```

This stakes 5 STX (5,000,000 micro-STX) and returns your new total stake.

### Create a Proposal

Create a governance proposal (requires minimum 1 STX staked):

```clarity
(contract-call? .ContentChain create-proposal
  "Ban Spam Accounts"
  u"Implement automated detection and removal of accounts posting repetitive spam content"
  "content-moderation")
```

Returns the proposal ID for tracking.

### Vote on a Proposal

Cast your vote using your staked voting power:

```clarity
;; Vote yes (true)
(contract-call? .ContentChain vote u1 true)

;; Vote no (false)
(contract-call? .ContentChain vote u2 false)
```

### Execute a Proposal

After the voting period ends, execute the proposal:

```clarity
(contract-call? .ContentChain execute-proposal
  u1
  u"Spam accounts will be automatically flagged after 10 identical posts within 24 hours")
```

Execution checks if quorum was met and if yes votes exceeded no votes.

### Query Functions

Check proposal details:
```clarity
(contract-call? .ContentChain get-proposal u1)
```

Check stakeholder information:
```clarity
(contract-call? .ContentChain get-stakeholder 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

Check proposal status:
```clarity
(contract-call? .ContentChain get-proposal-status u1)
```

Get approved policy:
```clarity
(contract-call? .ContentChain get-policy "content-moderation")
```

Check quorum status:
```clarity
(contract-call? .ContentChain check-quorum u1)
```

### Withdraw Stake

Withdraw staked tokens:

```clarity
(contract-call? .ContentChain withdraw-stake u2000000)
```

Withdraws 2 STX from your stake.

## Contract Functions Documentation

### Public Functions

#### `register-stakeholder`
```clarity
(register-stakeholder (stake-amount uint)) -> (response uint uint)
```
Register or increase stake as a stakeholder. Transfers STX to the contract and increases voting power.

**Parameters:**
- `stake-amount`: Amount in micro-STX to stake (must be > 0)

**Returns:** New total stake amount

**Errors:**
- `err-invalid-parameters` (u107): Invalid stake amount

---

#### `withdraw-stake`
```clarity
(withdraw-stake (amount uint)) -> (response uint uint)
```
Withdraw staked tokens back to your account.

**Parameters:**
- `amount`: Amount in micro-STX to withdraw

**Returns:** Remaining stake amount

**Errors:**
- `err-not-found` (u101): Not registered as stakeholder
- `err-insufficient-stake` (u106): Insufficient stake balance

---

#### `create-proposal`
```clarity
(create-proposal (title (string-ascii 100)) (description (string-utf8 500)) (policy-type (string-ascii 50))) -> (response uint uint)
```
Create a new governance proposal. Requires minimum stake of 1 STX.

**Parameters:**
- `title`: Proposal title (1-100 ASCII characters)
- `description`: Detailed description (1-500 UTF-8 characters)
- `policy-type`: Category identifier (1-50 ASCII characters)

**Returns:** Proposal ID

**Errors:**
- `err-insufficient-stake` (u106): Below minimum stake requirement
- `err-invalid-parameters` (u107): Empty title or description

---

#### `vote`
```clarity
(vote (proposal-id uint) (vote-yes bool)) -> (response bool uint)
```
Cast a vote on an active proposal. Voting power equals staked amount.

**Parameters:**
- `proposal-id`: ID of the proposal
- `vote-yes`: true for yes, false for no

**Returns:** Success boolean

**Errors:**
- `err-not-found` (u101): Proposal not found
- `err-insufficient-stake` (u106): No stake registered
- `err-already-voted` (u102): Already voted on this proposal
- `err-proposal-expired` (u103): Voting period ended

---

#### `execute-proposal`
```clarity
(execute-proposal (proposal-id uint) (policy-content (string-utf8 1000))) -> (response {success: bool, passed: bool} uint)
```
Execute a proposal after voting period ends. Updates policy if passed.

**Parameters:**
- `proposal-id`: ID of the proposal to execute
- `policy-content`: Policy text to store if passed (max 1000 characters)

**Returns:** Execution result with pass status

**Errors:**
- `err-not-found` (u101): Proposal not found
- `err-proposal-active` (u108): Voting period still active
- `err-proposal-already-executed` (u105): Already executed

---

### Read-Only Functions

#### `get-proposal`
Returns complete proposal information including votes and status.

#### `get-stakeholder`
Returns stakeholder's stake amount and last update time.

#### `get-vote`
Returns a specific vote record including vote choice and stake used.

#### `get-policy`
Returns approved policy content by policy type.

#### `get-proposal-count`
Returns total number of proposals created.

#### `get-total-stake`
Returns total STX staked in the system.

#### `check-quorum`
Checks if a proposal has reached the 30% quorum threshold.

#### `get-proposal-status`
Returns comprehensive status including active state, execution status, and vote tallies.

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and test functions interactively in the REPL.

### Testnet Deployment

1. Configure your testnet wallet in Clarinet.toml:
```toml
[network.testnet]
stacks_node_rpc_address = "https://stacks-node-api.testnet.stacks.co"
```

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Note the contract address for interactions.

### Mainnet Deployment

1. Ensure thorough testing and auditing is complete.

2. Configure mainnet settings in Clarinet.toml:
```toml
[network.mainnet]
stacks_node_rpc_address = "https://stacks-node-api.mainnet.stacks.co"
```

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/).

### Post-Deployment

1. Verify contract functions using read-only calls
2. Test with small stakes before announcing publicly
3. Document the deployed contract address
4. Set up monitoring for contract events

## Security Notes

### Auditing Recommendations

- **Third-Party Audit**: Obtain professional smart contract audit before mainnet deployment
- **Test Coverage**: Ensure comprehensive test coverage for all functions and edge cases
- **Stake Safety**: Test stake withdrawal mechanisms thoroughly
- **Voting Logic**: Verify vote counting and quorum calculations

### Known Considerations

1. **Stake Locking**: Users can withdraw stakes even with active votes; consider implementing vote-based locking if needed
2. **Proposal Spam**: Minimum stake requirement (1 STX) prevents but doesn't eliminate proposal spam
3. **Execution Timing**: Anyone can execute proposals after expiry; consider access controls if needed
4. **Vote Changes**: Users cannot change votes once cast; this is by design for immutability
5. **Quorum Gaming**: Monitor for coordinated attempts to prevent quorum on controversial proposals

### Best Practices

- **Start Small**: Begin with smaller stakes to test the system
- **Monitor Proposals**: Actively participate in governance to prevent malicious proposals
- **Verify Execution**: Always check proposal details before executing
- **Regular Audits**: Periodically review approved policies and governance participation
- **Community Guidelines**: Establish off-chain governance processes to complement on-chain voting

### Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Reserved for owner-only operations |
| u101 | err-not-found | Resource not found |
| u102 | err-already-voted | User already voted on proposal |
| u103 | err-proposal-expired | Voting period ended |
| u104 | err-proposal-not-passed | Proposal did not pass |
| u105 | err-proposal-already-executed | Proposal already executed |
| u106 | err-insufficient-stake | Insufficient stake amount |
| u107 | err-invalid-parameters | Invalid input parameters |
| u108 | err-proposal-active | Proposal still in voting period |

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## License

ISC

## Support

For questions, issues, or contributions, please open an issue in the repository or contact the development team.

---

Built with Clarity on Stacks Blockchain
