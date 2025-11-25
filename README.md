# CodeCombat

A decentralized programming competition platform on the Stacks blockchain with automated judging, test case validation, and efficiency scoring.

## Overview

CodeCombat is a Clarity smart contract that enables developers to create and participate in programming competitions with transparent, on-chain judging. The platform evaluates submissions based on test case completion, code efficiency, and submission speed, distributing prizes automatically to winners.

## Features

- **Competition Management**: Create custom programming competitions with configurable parameters
- **Automated Scoring**: Multi-factor evaluation system considering test cases, efficiency, and completion time
- **Prize Pool System**: Automatic collection of entry fees and distribution to winners
- **Participant Tracking**: On-chain registration and submission tracking
- **Time-Based Judging**: Block height-based timing for fair competition windows
- **Flexible Configuration**: Customizable entry fees, participant limits, and competition duration
- **Transparent Results**: All submissions and scores stored immutably on-chain
- **Security Controls**: Authorization checks and validation for all critical operations

## Technical Specifications

### Blockchain Details

- **Platform**: Stacks Blockchain
- **Language**: Clarity (Version 3)
- **Consensus**: Proof of Transfer (PoX)
- **Token Standard**: STX for prize pools and entry fees

### Contract Architecture

**Data Structures:**
- `competitions`: Stores competition metadata and status
- `participants`: Tracks registered users per competition
- `submissions`: Records submission details and scores
- `leaderboard`: Maintains top scores for each competition

**Scoring Algorithm:**
```
Total Score (100 points max) =
  - Test Cases: 40 points (test-cases-passed / total-test-cases * 40)
  - Efficiency: 30 points (efficiency-score * 0.3)
  - Speed Bonus: 30 points (tiered based on completion time)
    - <= 10 blocks: 30 points
    - <= 50 blocks: 20 points
    - <= 100 blocks: 10 points
    - > 100 blocks: 5 points
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)
- [Stacks CLI](https://docs.stacks.co/docs/write-smart-contracts/cli-wallet-quickstart) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CodeCombat
```

2. Navigate to the contract directory:
```bash
cd CodeCombat_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Creating a Competition

```clarity
(contract-call? .CodeCombat create-competition
  "Algorithm Challenge 2024"
  "Solve the shortest path problem with optimal time complexity"
  u1000000  ;; 1 STX entry fee (in microSTX)
  u1000     ;; Start block
  u2000     ;; End block
  u50       ;; Max 50 participants
)
;; Returns: (ok u1) - competition ID
```

### Registering for a Competition

```clarity
(contract-call? .CodeCombat register-for-competition u1)
;; Transfers entry fee and registers participant
;; Returns: (ok true)
```

### Submitting a Solution

```clarity
(contract-call? .CodeCombat submit-solution
  u1    ;; competition-id
  u8    ;; test-cases-passed
  u10   ;; total-test-cases
  u85   ;; efficiency-score (0-100)
)
;; Returns: (ok <calculated-score>)
```

### Finalizing a Competition

```clarity
;; Only competition creator or contract owner after end-block
(contract-call? .CodeCombat finalize-competition u1)
;; Returns: (ok true)
```

### Setting the Winner

```clarity
;; Competition creator or owner sets the winner
(contract-call? .CodeCombat set-winner u1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok true)
```

### Claiming Prize

```clarity
;; Winner claims prize after competition is finalized
(contract-call? .CodeCombat claim-prize u1)
;; Returns: (ok <prize-amount>)
```

## Contract Functions Documentation

### Public Functions

#### `create-competition`
Creates a new programming competition.

**Parameters:**
- `title` (string-ascii 100): Competition title
- `description` (string-ascii 500): Competition description
- `entry-fee` (uint): Entry fee in microSTX
- `start-block` (uint): Block height when competition starts
- `end-block` (uint): Block height when competition ends
- `max-participants` (uint): Maximum number of participants

**Returns:** `(ok uint)` - Competition ID

**Errors:**
- `ERR-INVALID-PARAMETERS` (u110): Invalid parameters provided

---

#### `register-for-competition`
Register for an active competition by paying the entry fee.

**Parameters:**
- `competition-id` (uint): ID of the competition

**Returns:** `(ok bool)`

**Errors:**
- `ERR-COMPETITION-NOT-FOUND` (u101): Competition doesn't exist
- `ERR-COMPETITION-CLOSED` (u102): Competition not active or outside time window
- `ERR-ALREADY-REGISTERED` (u103): Already registered
- `ERR-INVALID-PARAMETERS` (u110): Competition is full

---

#### `submit-solution`
Submit a solution with test results and efficiency metrics.

**Parameters:**
- `competition-id` (uint): ID of the competition
- `test-cases-passed` (uint): Number of test cases passed
- `total-test-cases` (uint): Total number of test cases
- `efficiency-score` (uint): Code efficiency score (0-100)

**Returns:** `(ok uint)` - Calculated total score

**Errors:**
- `ERR-COMPETITION-NOT-FOUND` (u101): Competition doesn't exist
- `ERR-NOT-REGISTERED` (u104): User not registered
- `ERR-COMPETITION-CLOSED` (u102): Competition ended or not started
- `ERR-ALREADY-SUBMITTED` (u106): Already submitted solution
- `ERR-INVALID-SCORE` (u105): Invalid score values

---

#### `finalize-competition`
Mark competition as finalized after end block. Only creator or contract owner.

**Parameters:**
- `competition-id` (uint): ID of the competition

**Returns:** `(ok bool)`

**Errors:**
- `ERR-COMPETITION-NOT-FOUND` (u101): Competition doesn't exist
- `ERR-NOT-AUTHORIZED` (u100): Not authorized
- `ERR-COMPETITION-ACTIVE` (u108): Competition hasn't ended yet

---

#### `set-winner`
Set the winner of a finalized competition. Only creator or contract owner.

**Parameters:**
- `competition-id` (uint): ID of the competition
- `winner` (principal): Winner's address

**Returns:** `(ok bool)`

**Errors:**
- `ERR-COMPETITION-NOT-FOUND` (u101): Competition doesn't exist
- `ERR-NOT-AUTHORIZED` (u100): Not authorized
- `ERR-NOT-REGISTERED` (u104): Winner not registered
- `ERR-COMPETITION-ACTIVE` (u108): Competition not finalized
- `ERR-NO-SUBMISSIONS` (u109): Winner has no submission

---

#### `claim-prize`
Winner claims the prize pool after competition finalization.

**Parameters:**
- `competition-id` (uint): ID of the competition

**Returns:** `(ok uint)` - Prize amount claimed

**Errors:**
- `ERR-COMPETITION-NOT-FOUND` (u101): Competition doesn't exist
- `ERR-COMPETITION-ACTIVE` (u108): Competition not finalized
- `ERR-NO-SUBMISSIONS` (u109): No winner set
- `ERR-NOT-AUTHORIZED` (u100): Not the winner

---

#### `cancel-competition`
Cancel a competition before it starts. Only creator.

**Parameters:**
- `competition-id` (uint): ID of the competition

**Returns:** `(ok bool)`

**Errors:**
- `ERR-COMPETITION-NOT-FOUND` (u101): Competition doesn't exist
- `ERR-NOT-AUTHORIZED` (u100): Not the creator
- `ERR-COMPETITION-ACTIVE` (u108): Competition already started

---

### Read-Only Functions

#### `get-competition`
Retrieve competition details.

**Parameters:**
- `competition-id` (uint): ID of the competition

**Returns:** `(ok (optional {...}))` - Competition data

---

#### `get-participant-status`
Get participant registration status.

**Parameters:**
- `competition-id` (uint): ID of the competition
- `participant` (principal): Participant address

**Returns:** `(ok (optional {...}))` - Participant data

---

#### `get-submission`
Get submission details for a participant.

**Parameters:**
- `competition-id` (uint): ID of the competition
- `participant` (principal): Participant address

**Returns:** `(ok (optional {...}))` - Submission data

---

#### `is-registered`
Check if a user is registered for a competition.

**Parameters:**
- `competition-id` (uint): ID of the competition
- `participant` (principal): Participant address

**Returns:** `(ok bool)`

---

#### `get-competition-count`
Get total number of competitions created.

**Returns:** `(ok uint)` - Competition counter

---

### Private Functions

#### `calculate-total-score`
Internal function calculating final score based on test cases, efficiency, and time.

## Deployment Guide

### Local Development (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy and test in REPL:
```clarity
(contract-call? .CodeCombat create-competition "Test Competition" "Description" u1000000 u10 u100 u10)
```

### Testnet Deployment

1. Configure your settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production parameters

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

5. Verify contract on [Stacks Explorer](https://explorer.stacks.co/)

## Security Notes

### Access Control

- **Competition Creation**: Open to all users
- **Finalization**: Restricted to competition creator or contract owner
- **Winner Selection**: Restricted to competition creator or contract owner
- **Prize Claims**: Restricted to designated winner only

### Security Considerations

1. **Entry Fee Handling**: Entry fees are transferred to the contract and held until prize distribution
2. **Double Claim Prevention**: Prize pool is cleared after claiming to prevent re-entrancy
3. **Registration Validation**: Users cannot register multiple times for same competition
4. **Submission Limits**: Each participant can only submit once per competition
5. **Time Window Enforcement**: Strict validation of block heights for competition lifecycle
6. **Score Validation**: Test case counts and efficiency scores are validated before acceptance

### Best Practices

- Always verify competition parameters before registration
- Check competition status and timing before submitting solutions
- Ensure sufficient STX balance for entry fees
- Monitor block height to submit within competition window
- Competition creators should finalize competitions promptly after end block
- Winners should claim prizes soon after finalization

### Known Limitations

1. **Manual Winner Selection**: Winner must be set manually by creator/owner after finalization
2. **No Refunds**: Entry fees are non-refundable once competition starts
3. **Single Submission**: Participants can only submit once; no revisions allowed
4. **Off-Chain Judging**: Actual code submission and test execution happens off-chain
5. **Leaderboard**: Leaderboard map is defined but not actively populated by current functions

## Development

### Running Tests

```bash
clarinet test
```

### Code Validation

```bash
clarinet check
```

### Contract Analysis

```bash
clarinet analyze
```

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Unauthorized access attempt |
| u101 | ERR-COMPETITION-NOT-FOUND | Competition does not exist |
| u102 | ERR-COMPETITION-CLOSED | Competition is closed or ended |
| u103 | ERR-ALREADY-REGISTERED | User already registered |
| u104 | ERR-NOT-REGISTERED | User not registered for competition |
| u105 | ERR-INVALID-SCORE | Invalid score parameters |
| u106 | ERR-ALREADY-SUBMITTED | Solution already submitted |
| u107 | ERR-INSUFFICIENT-FUNDS | Insufficient STX for entry fee |
| u108 | ERR-COMPETITION-ACTIVE | Competition still active |
| u109 | ERR-NO-SUBMISSIONS | No submissions found |
| u110 | ERR-INVALID-PARAMETERS | Invalid function parameters |

## Contributing

Contributions are welcome. Please ensure all tests pass and code is properly formatted before submitting pull requests.

## License

This project is provided as-is for educational and commercial use.

## Support

For issues, questions, or contributions, please open an issue on the project repository.
