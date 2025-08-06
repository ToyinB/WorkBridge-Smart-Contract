# WorkBridge Smart Contract

A decentralized escrow system for managing freelance and contract work on the Stacks blockchain. WorkBridge enables secure, milestone-based payments with built-in dispute resolution.

## Overview

WorkBridge eliminates trust issues in freelance work by:
- Holding employer funds in escrow until work completion
- Breaking payments into manageable phases/milestones
- Providing neutral arbitration for disputes
- Ensuring transparent, automated fund releases

## Key Features

### 🔒 **Secure Escrow**
- Funds are locked in the smart contract when a job is created
- Payments only release upon employer approval or arbitration resolution
- No risk of non-payment for completed work

### 📋 **Phase-Based Payments**
- Break large projects into smaller, manageable phases
- Each phase has its own deliverables and payment amount
- Progressive payment as work is completed and approved

### ⚖️ **Dispute Resolution**
- Built-in arbitration system for disagreements
- Neutral third-party arbitrators resolve disputes
- 5% arbitration fee split from remaining funds

### 🎯 **Transparent Process**
- All job details, phase progress, and payments are on-chain
- Real-time status tracking for both parties
- Immutable record of all transactions

## How It Works

### 1. **Job Creation**
```clarity
(create-job job-details total-payment phase-count arbitrator)
```
- Employer creates a job with total payment amount
- Funds are immediately locked in escrow
- Specifies number of phases and chosen arbitrator

### 2. **Job Acceptance**
```clarity
(accept-job job-id)
```
- Contractor accepts the available job
- Job status changes from "open" to "in-progress"

### 3. **Phase Setup**
```clarity
(set-phase job-id phase-id payment-amount phase-details)
```
- Employer defines each phase with specific payment amounts and requirements
- Total phase payments should equal the total job payment

### 4. **Work Submission**
```clarity
(submit-phase job-id phase-id work-evidence)
```
- Contractor submits completed work with evidence/proof
- Phase status changes to "submitted" awaiting approval

### 5. **Payment Release**
```clarity
(approve-phase job-id phase-id)
```
- Employer reviews and approves completed phase
- Payment is automatically released to contractor
- Process repeats for each phase

### 6. **Dispute Resolution** (if needed)
```clarity
(start-arbitration job-id dispute-reason)
(resolve-arbitration job-id employer-percentage contractor-percentage)
```
- Either party can initiate arbitration
- Chosen arbitrator decides fund distribution
- 5% fee deducted for arbitration service

## Contract Functions

### Read-Only Functions
- `get-job-info(job-id)` - Retrieve job details
- `get-phase-info(job-id, phase-id)` - Get phase information
- `get-escrow-info(job-id)` - Check escrow balance and payments

### Public Functions
- `create-job()` - Create new job with escrow
- `accept-job()` - Accept available job
- `set-phase()` - Define phase requirements and payment
- `submit-phase()` - Submit completed work
- `approve-phase()` - Approve work and release payment
- `start-arbitration()` - Initiate dispute process
- `resolve-arbitration()` - Arbitrator resolves dispute

## Job Status Flow

```
open → in-progress → completed
  ↓         ↓
disputed → resolved
```

## Phase Status Flow

```
pending → submitted → completed
```

## Error Codes

- `u100` - Admin only operation
- `u101` - Job/phase not found
- `u102` - Already exists
- `u103` - Unauthorized action
- `u104` - Wrong status for operation
- `u105` - Insufficient funds
- `u106` - Invalid percentage

## Security Features

- **Fund Safety**: All payments locked in contract until legitimate release
- **Authorization**: Strict role-based permissions for all operations
- **Status Validation**: Operations only allowed in appropriate job/phase states
- **Arbitration**: Neutral dispute resolution prevents deadlocks

## Use Cases

- **Freelance Development**: Web development, app creation, software projects
- **Creative Services**: Design work, content creation, marketing campaigns
- **Consulting**: Business consulting, technical advisory, research projects
- **Any Service Work**: Where trust and milestone-based payments are important

## Getting Started

1. Deploy the contract to Stacks blockchain
2. Employers create jobs with `create-job()`
3. Contractors browse and accept with `accept-job()`
4. Define work phases with `set-phase()`
5. Submit work, get approvals, receive payments
6. Use arbitration if disputes arise

## Benefits

**For Employers:**
- Pay only for completed, approved work
- Clear milestone tracking
- Dispute resolution protection

**For Contractors:**
- Guaranteed payment for approved work
- Protected from scope creep
- Fair arbitration process

**For Arbitrators:**
- Earn fees for dispute resolution
- Help maintain platform trust
- Simple percentage-based resolution

---

*WorkBridge: Bridging the gap between employers and contractors with secure, transparent, blockchain-based payments.*