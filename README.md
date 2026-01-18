# CreatorScore

A Clarity smart contract for NFT creator reputation tracking on the Stacks blockchain. CreatorScore provides a comprehensive system for measuring and verifying NFT creator authenticity, royalty compliance, and collection performance through decentralized oracle-based quality verification.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Considerations](#security-considerations)
- [License](#license)

## Overview

CreatorScore addresses the growing need for trust and transparency in NFT marketplaces by providing an on-chain reputation system for creators. The contract tracks three key metrics:

1. **Authenticity Score** - Measures the legitimacy and originality of creator content
2. **Royalty Compliance Score** - Tracks adherence to royalty payment expectations
3. **Performance Score** - Reflects sales activity and market success

These component scores are weighted and combined into an overall reputation score, enabling marketplaces and collectors to make informed decisions about creator trustworthiness.

## Features

### Creator Reputation Management
- Self-registration system for creators with initial neutral scores
- Multi-dimensional scoring across authenticity, royalty compliance, and performance
- Weighted overall score calculation (40% authenticity, 35% royalty compliance, 25% performance)
- Verification status tracking (pending, approved, rejected)

### Collection Tracking
- NFT collection registration linked to creator profiles
- Royalty rate configuration (capped at 25% / 2500 basis points)
- Floor price and total volume tracking
- Per-collection verification status

### Oracle-Based Verification
- Decentralized oracle registry for trusted verifiers
- Metadata hash verification for content authenticity
- Verification records stored on-chain with timestamps
- Self-verification prevention for integrity

### Royalty Compliance Monitoring
- Expected vs. actual payment tracking per collection
- Automatic compliance rate calculation
- Score updates based on payment history

### Performance Analytics
- Sales recording with automatic score updates
- Collection volume and floor price tracking
- Historical data preservation

## Technical Specifications

| Attribute | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Score Range | 0-100 |
| Initial Score | 50 |
| Max Royalty | 25% (2500 bps) |
| Royalty Denominator | 10000 (basis points) |

### Score Weighting Formula

```
overall_score = (authenticity * 40 + royalty_compliance * 35 + performance * 25) / 100
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission |
| u101 | ERR-CREATOR-NOT-FOUND | Creator not registered |
| u102 | ERR-COLLECTION-NOT-FOUND | Collection does not exist |
| u103 | ERR-ALREADY-REGISTERED | Entity already exists |
| u104 | ERR-INVALID-SCORE | Score outside 0-100 range |
| u105 | ERR-NOT-ORACLE | Caller is not an active oracle |
| u106 | ERR-INVALID-VERIFICATION | Verification data invalid |
| u107 | ERR-COLLECTION-EXISTS | Collection already registered |
| u108 | ERR-INVALID-ROYALTY | Royalty exceeds maximum |
| u109 | ERR-SELF-VERIFICATION | Oracles cannot verify themselves |

### Verification Status Codes

| Code | Status |
|------|--------|
| u0 | PENDING |
| u1 | APPROVED |
| u2 | REJECTED |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) v16 or higher (for testing)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/CreatorScore.git
cd CreatorScore
```

2. Install dependencies:
```bash
cd CreatorScore_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

### Project Structure

```
CreatorScore/
├── README.md
├── CreatorScore_contract/
│   ├── Clarinet.toml
│   ├── contracts/
│   │   └── CreatorScore.clar
│   ├── tests/
│   ├── settings/
│   ├── package.json
│   ├── tsconfig.json
│   └── vitest.config.js
└── .gitignore
```

## Usage Examples

### Register as a Creator

```clarity
;; Any principal can register as a creator
(contract-call? .CreatorScore register-creator)
;; Returns: (ok true)
```

### Create a Collection

```clarity
;; Create a collection with 5% royalty and 1000 items
(contract-call? .CreatorScore create-collection
    "My NFT Collection"  ;; name (max 64 chars)
    u500                 ;; royalty in basis points (5%)
    u1000                ;; total items
)
;; Returns: (ok u1) - the collection ID
```

### Query Creator Score

```clarity
;; Get overall score
(contract-call? .CreatorScore get-creator-score 'SP123...)
;; Returns: (some u50)

;; Get detailed breakdown
(contract-call? .CreatorScore get-creator-detailed-scores 'SP123...)
;; Returns: (some { authenticity: u50, royalty-compliance: u50, performance: u50, overall: u50 })
```

### Oracle Operations (Authorized Only)

```clarity
;; Submit verification (oracle only)
(contract-call? .CreatorScore submit-verification
    'SP_CREATOR...           ;; creator principal
    u1                       ;; collection ID
    "metadata-authenticity"  ;; verification type
    true                     ;; result (pass/fail)
    0x1234...                ;; metadata hash (32 bytes)
)

;; Update authenticity score (oracle only)
(contract-call? .CreatorScore update-authenticity-score 'SP_CREATOR... u85)

;; Record royalty payment (oracle only)
(contract-call? .CreatorScore record-royalty-payment
    u1      ;; collection ID
    u1000   ;; expected payment
    u1000   ;; actual payment
)

;; Record sale (oracle only)
(contract-call? .CreatorScore record-sale u1 u5000000) ;; collection ID, sale price
```

### Admin Operations (Contract Owner Only)

```clarity
;; Add oracle
(contract-call? .CreatorScore add-oracle 'SP_ORACLE...)

;; Remove oracle
(contract-call? .CreatorScore remove-oracle 'SP_ORACLE...)
```

## Contract Functions

### Public Functions

| Function | Parameters | Description | Access |
|----------|------------|-------------|--------|
| `register-creator` | none | Register caller as a new creator | Anyone |
| `create-collection` | name, royalty-bps, total-items | Create new NFT collection | Registered creators |
| `add-oracle` | oracle (principal) | Add trusted oracle | Contract owner |
| `remove-oracle` | oracle (principal) | Deactivate oracle | Contract owner |
| `submit-verification` | creator, collection-id, type, result, hash | Submit verification result | Active oracles |
| `update-authenticity-score` | creator, new-score | Update creator authenticity | Active oracles |
| `record-royalty-payment` | collection-id, expected, actual | Record royalty payment | Oracles/Owner |
| `record-sale` | collection-id, sale-price | Record NFT sale | Oracles/Owner |
| `update-floor-price` | collection-id, new-floor-price | Update collection floor | Oracles/Owner |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-creator` | creator (principal) | Full creator profile |
| `get-creator-score` | creator (principal) | Overall score (0-100) |
| `get-creator-detailed-scores` | creator (principal) | All score components |
| `get-collection` | collection-id (uint) | Collection data |
| `is-collection-verified` | collection-id (uint) | Verification status (bool) |
| `get-oracle` | oracle (principal) | Oracle info |
| `check-is-oracle` | address (principal) | Active oracle check (bool) |
| `get-verification` | verification-id (uint) | Verification record |
| `get-royalty-payments` | collection-id (uint) | Payment tracking data |
| `get-creator-collection-at-index` | creator, index | Collection by index |
| `get-stats` | none | Global statistics |
| `is-creator-verified` | creator (principal) | Verified status (bool) |
| `get-royalty-compliance` | creator (principal) | Compliance score |

## Deployment Guide

### Local Development

1. Start the Clarinet console:
```bash
cd CreatorScore_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL.

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`.

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Apply deployment:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet.

2. Configure `settings/Mainnet.toml` with production settings.

3. Generate and review deployment plan:
```bash
clarinet deployments generate --mainnet
```

4. Apply deployment (requires STX for transaction fees):
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

1. Add trusted oracles:
```clarity
(contract-call? .CreatorScore add-oracle 'SP_TRUSTED_ORACLE...)
```

2. Verify contract is operational:
```clarity
(contract-call? .CreatorScore get-stats)
```

## Security Considerations

### Access Control

- **Contract Owner**: Only the deploying principal can add/remove oracles
- **Oracles**: Trusted entities that can update scores and submit verifications
- **Creators**: Can only register themselves and create their own collections
- **Self-Verification Prevention**: Oracles cannot verify their own collections

### Score Integrity

- Scores are bounded between 0 and 100
- Royalty rates are capped at 25% to prevent abuse
- All score updates require oracle authorization
- Weighted averaging prevents single-metric manipulation

### Data Immutability

- Verification records are permanently stored on-chain
- Timestamp tracking via `stacks-block-height` ensures auditability
- Creator registration times are immutable

### Recommendations

1. **Oracle Selection**: Carefully vet oracle principals before adding them to the registry
2. **Monitoring**: Regularly audit oracle activities through verification records
3. **Multi-Oracle Strategy**: Consider requiring multiple oracle verifications for critical updates
4. **Key Management**: Securely manage the contract owner private key
5. **Upgrade Path**: Plan for contract upgrades as the protocol evolves

### Known Limitations

- Contract owner is set at deployment and cannot be transferred
- No built-in mechanism for disputing scores
- Oracles have significant trust requirements
- No rate limiting on oracle operations

## Running Tests

```bash
cd CreatorScore_contract
npm test
```

Or using Clarinet directly:

```bash
clarinet test
```

## License

This project is open source. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue in the repository.
