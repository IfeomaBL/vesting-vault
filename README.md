# VestingVault

A decentralized token vesting platform built on the Stacks blockchain using Clarity smart contracts.

## Overview

VestingVault enables organizations and DAOs to programmatically lock and release tokens to beneficiaries over customizable cliff periods. Every schedule is transparent, on-chain, and tamper-proof.

## Features

- Create vesting schedules with configurable cliff periods
- Set per-stakeholder allocation percentages (in basis points)
- Register claims that unlock after cliff periods
- Reassign beneficiary ownership
- Enable/disable schedules without deleting state

## Contract Functions

### Read-Only
| Function | Description |
|---|---|
| `get-schedule-details` | Retrieve full vesting schedule by ID |
| `get-claim-record` | Fetch a claimant's lock record |
| `get-allocation-info` | Get a stakeholder's allocation percentage |
| `is-claim-unlocked` | Check if a claim has passed its unlock block |
| `total-vesting-schedules` | Total number of schedules created |

### Public
| Function | Description |
|---|---|
| `create-vesting-schedule` | Register a new vesting schedule |
| `set-stakeholder-allocation` | Assign allocation basis points to a stakeholder |
| `register-claim` | Lock tokens under a vesting schedule |
| `distribute-vesting-payout` | Trigger payout distribution (creator only) |
| `update-vesting-schedule` | Edit schedule parameters |
| `reassign-beneficiary` | Transfer ownership of a schedule |

## Error Codes

| Code | Constant | Meaning |
|---|---|---|
| u1 | ERR-NOT-AUTHORIZED | Caller is not the schedule owner |
| u2 | ERR-ALREADY-EXISTS | Duplicate entry detected |
| u3 | ERR-NOT-FOUND | Schedule or record does not exist |
| u4 | ERR-BAD-INPUT | Malformed function argument |
| u5 | ERR-SCHEDULE-INACTIVE | Schedule has been disabled |
| u6 | ERR-TRANSFER-FAILED | STX transfer unsuccessful |
| u7 | ERR-BAD-ALLOCATION | Basis points exceed 10000 |
| u8 | ERR-ZERO-TOKENS | Token amount must be greater than zero |
| u9 | ERR-ZERO-CLIFF | Cliff period must be at least 1 day |
| u10 | ERR-OUT-OF-RANGE | Schedule ID is invalid |
| u11 | ERR-NULL-PRINCIPAL | Cannot use burn address as principal |

## Block Time Approximation

Cliff periods are calculated using ~144 blocks per day on the Stacks network (roughly 10-minute block times).

## Usage Example
```clarity
;; Create a 180-day vesting schedule
(contract-call? .vesting-vault create-vesting-schedule
  u"Team Allocation Q1"
  u"Tokens vested for core contributors"
  0x...
  u500000
  u180
)
```

## Security

- Only schedule creators can modify, disable, or reassign their schedules
- Burn address (`SP000...`) is explicitly blocked as a valid principal
- All IDs are validated against the total counter before any state mutation
