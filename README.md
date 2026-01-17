# InstDAO

Institutional governance smart contract for rule-making and administrative policy approval on the Stacks blockchain. InstDAO features faculty-student participation with weighted voting and multi-phase voting mechanics designed for academic institutional governance.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

InstDAO is a decentralized autonomous organization (DAO) contract built in Clarity for the Stacks blockchain. It provides a comprehensive governance framework tailored for academic institutions, enabling transparent and democratic decision-making through a structured multi-phase voting process involving faculty and students.

The contract implements a proposal lifecycle that moves through distinct phases: Draft, Discussion, Faculty Vote, Student Vote, Final Approval, and Execution. This ensures thorough vetting of proposals before implementation.

## Features

### Member Management
- Three distinct roles: Faculty, Student, and Admin
- Role-based access control for different governance actions
- Weighted voting power (Faculty: 3x, Student: 1x)
- Member activity tracking (proposals created, votes cast)
- Admin-controlled member addition and removal

### Proposal System
- Three proposal types: Rule, Policy, and Amendment
- Multi-phase proposal lifecycle
- Endorsement system requiring 3 endorsements to advance from draft
- Title (100 characters) and description (1000 characters UTF-8) support
- Proposal tracking with unique IDs

### Multi-Phase Voting Mechanics
- **Phase 0 - Draft**: Initial proposal creation
- **Phase 1 - Discussion**: Community discussion period (~1 day / 144 blocks)
- **Phase 2 - Faculty Vote**: Faculty members vote (~2 days / 288 blocks)
- **Phase 3 - Student Vote**: Student members vote (~2 days / 288 blocks)
- **Phase 4 - Final Approval**: Admin approval required
- **Phase 5 - Executed**: Proposal implemented
- **Phase 6 - Rejected**: Proposal did not pass

### Governance Parameters
- 30% quorum requirement for valid votes
- 60% approval threshold for passing proposals
- Configurable voting durations based on block height
- Vote delegation support

### Emergency Controls
- Governance pause/resume functionality
- Contract ownership transfer capability

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Discussion Duration | 144 blocks (~1 day) |
| Voting Duration | 288 blocks (~2 days) |
| Quorum Percentage | 30% |
| Approval Threshold | 60% |
| Faculty Voting Weight | 3x |
| Student Voting Weight | 1x |
| Endorsements Required | 3 |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-ALREADY-MEMBER | Address is already a member |
| u102 | ERR-NOT-MEMBER | Address is not a member |
| u103 | ERR-PROPOSAL-NOT-FOUND | Proposal ID does not exist |
| u104 | ERR-INVALID-PHASE | Invalid phase for this action |
| u105 | ERR-ALREADY-VOTED | Member has already voted |
| u106 | ERR-VOTING-CLOSED | Voting period has ended |
| u107 | ERR-QUORUM-NOT-MET | Quorum not reached |
| u108 | ERR-INVALID-ROLE | Invalid role specified |
| u109 | ERR-PROPOSAL-EXISTS | Proposal already exists |
| u110 | ERR-INVALID-PROPOSAL-TYPE | Invalid proposal type |
| u111 | ERR-PHASE-TRANSITION-FAILED | Phase transition failed |
| u112 | ERR-INSUFFICIENT-VOTING-POWER | Insufficient voting power |

### Role Constants

| Role | Value | Voting Weight |
|------|-------|---------------|
| Faculty | u1 | 3x |
| Student | u2 | 1x |
| Admin | u3 | 0 (no voting) |

### Proposal Type Constants

| Type | Value |
|------|-------|
| Rule | u1 |
| Policy | u2 |
| Amendment | u3 |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/InstDAO.git
cd InstDAO
```

2. Install dependencies:
```bash
cd InstDAO_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

### Running Tests

```bash
npm test
```

Or using Clarinet directly:

```bash
clarinet test
```

### Local Development Console

```bash
clarinet console
```

## Usage Examples

### Initialize the Contract

After deployment, the contract owner must initialize:

```clarity
(contract-call? .InstDAO initialize)
```

### Adding Members

Add a faculty member (admin only):
```clarity
(contract-call? .InstDAO add-member 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1)
```

Add a student member (admin only):
```clarity
(contract-call? .InstDAO add-member 'SP3FBR2AGK5H9QBDH3EEN6DF8EK8JY7RX8QJ5SVTE u2)
```

### Creating a Proposal

Create a new rule proposal:
```clarity
(contract-call? .InstDAO create-proposal
    "Update Academic Calendar"
    u"Proposal to modify the academic calendar to include additional reading week in February for student wellness."
    u1)
```

### Endorsing a Proposal

Endorse a proposal to move it from draft to discussion:
```clarity
(contract-call? .InstDAO endorse-proposal u0)
```

### Voting on a Proposal

Cast a vote during the appropriate voting phase:
```clarity
;; Vote in favor
(contract-call? .InstDAO cast-vote u0 true)

;; Vote against
(contract-call? .InstDAO cast-vote u0 false)
```

### Delegating Votes

Delegate your voting power to another member:
```clarity
(contract-call? .InstDAO delegate-vote 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

Revoke delegation:
```clarity
(contract-call? .InstDAO revoke-delegation)
```

### Querying Proposal Status

```clarity
(contract-call? .InstDAO get-proposal-status u0)
```

## Contract Functions

### Public Functions

#### Administrative Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `initialize` | None | Initialize the contract owner as admin |
| `add-member` | `account: principal, role: uint` | Add a new member with specified role |
| `remove-member` | `account: principal` | Deactivate a member |
| `pause-governance` | None | Emergency pause all governance |
| `resume-governance` | None | Resume governance operations |
| `transfer-ownership` | `new-owner: principal` | Transfer contract ownership |

#### Proposal Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | `title: string-ascii, description: string-utf8, proposal-type: uint` | Create a new proposal |
| `endorse-proposal` | `proposal-id: uint` | Endorse a draft proposal |
| `start-faculty-voting` | `proposal-id: uint` | Transition from discussion to faculty voting |
| `end-faculty-voting` | `proposal-id: uint` | End faculty voting and evaluate results |
| `end-student-voting` | `proposal-id: uint` | End student voting and evaluate results |
| `execute-proposal` | `proposal-id: uint` | Execute an approved proposal |

#### Voting Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `cast-vote` | `proposal-id: uint, vote-for: bool` | Cast a vote on a proposal |
| `delegate-vote` | `delegate-to: principal` | Delegate voting power |
| `revoke-delegation` | None | Remove vote delegation |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-proposal` | `proposal-id: uint` | Full proposal details |
| `get-member` | `account: principal` | Member information |
| `get-vote` | `proposal-id: uint, voter: principal` | Vote details |
| `has-voted` | `proposal-id: uint, voter: principal` | Boolean |
| `get-delegation` | `delegator: principal` | Delegate address |
| `get-proposal-count` | None | Total proposals created |
| `get-member-counts` | None | Faculty and student counts |
| `get-endorsement-count` | `proposal-id: uint` | Number of endorsements |
| `has-endorsed` | `proposal-id: uint, endorser: principal` | Boolean |
| `is-governance-paused` | None | Boolean |
| `get-contract-owner` | None | Owner principal |
| `get-proposal-status` | `proposal-id: uint` | Proposal status summary |

## Deployment Guide

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or create a testnet configuration.

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Ensure all tests pass:
```bash
clarinet test
```

2. Review the contract code thoroughly.

3. Configure mainnet deployment:
```bash
clarinet deployments generate --mainnet
```

4. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Setup

1. Call `initialize` to set up the contract owner as admin
2. Add initial faculty and student members using `add-member`
3. Verify member counts using `get-member-counts`

## Security Notes

### Access Control

- Only the contract owner or admins can add/remove members
- Only the contract owner can pause/resume governance and transfer ownership
- Faculty can only vote during the faculty voting phase
- Students can only vote during the student voting phase
- Admins provide final approval but do not participate in regular voting

### Voting Integrity

- Members can only vote once per proposal
- Votes are recorded with the block height for auditability
- Quorum and approval thresholds are enforced programmatically
- Voting phases have time limits based on block height

### Emergency Controls

- The `pause-governance` function allows the contract owner to halt all proposal creation in emergencies
- This does not affect ongoing votes or executed proposals
- Use `resume-governance` to restore normal operations

### Best Practices

1. Verify all member addresses before adding them to the contract
2. Monitor proposal phases and transition them in a timely manner
3. Maintain adequate admin coverage for final approvals
4. Keep the contract owner key secure and consider multi-sig solutions
5. Test all governance processes on testnet before mainnet deployment
6. Regularly audit member lists and remove inactive participants

### Known Limitations

- Delegation does not automatically transfer voting power; it is recorded for reference
- Once a vote is cast, it cannot be changed
- Proposals cannot be modified after creation
- The contract does not implement automatic phase transitions; they must be triggered manually

## Project Structure

```
InstDAO/
├── InstDAO_contract/
│   ├── contracts/
│   │   └── InstDAO.clar        # Main contract
│   ├── tests/                   # Test files
│   ├── settings/                # Deployment configurations
│   ├── Clarinet.toml           # Clarinet configuration
│   ├── package.json            # Node.js dependencies
│   ├── tsconfig.json           # TypeScript configuration
│   └── vitest.config.js        # Test configuration
├── README.md                    # This file
└── .gitignore                   # Git ignore rules
```

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/your-feature`)
3. Commit your changes (`git commit -am 'Add your feature'`)
4. Push to the branch (`git push origin feature/your-feature`)
5. Create a Pull Request

## Support

For questions and support, please open an issue in the GitHub repository.
