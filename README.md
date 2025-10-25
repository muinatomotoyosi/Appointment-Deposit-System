# Appointment Deposit System

A robust Clarity smart contract for managing appointments with deposit guarantees on the Stacks blockchain. This system ensures accountability for both service providers and clients through an escrow-based deposit mechanism.

## Overview

The Appointment Deposit System allows clients to book appointments with service providers by placing a deposit in escrow. The deposit is automatically distributed based on appointment outcomes, protecting both parties from no-shows and late cancellations.

## Key Features

### 🔐 Deposit Escrow System
- Clients lock deposits when creating appointments
- Funds held securely in contract until appointment resolution
- Automatic distribution based on outcome

### 📊 Comprehensive Statistics
- Track provider performance (completions, cancellations, no-shows)
- Monitor client behavior and appointment history
- View total earnings for providers

### 💰 Smart Payment Distribution
- Configurable platform fee (default: 5%)
- Automatic payment splitting on completion
- Provider receives deposit minus platform fee
- Refunds for valid cancellations

### ⏰ Time-Based Controls
- Cancellation deadline enforcement (default: 24 hours)
- Future appointment scheduling validation
- No-show marking only after scheduled time

### 🛡️ Security Features
- Authorization checks on all critical functions
- Status transition validation
- Transfer failure handling
- Comprehensive error codes

## Appointment Lifecycle

```
1. PENDING → Client creates appointment with deposit
2. CONFIRMED → Provider confirms appointment (optional)
3. COMPLETED → Provider marks as complete, receives payment
   OR
   CANCELLED → Client cancels (before deadline), receives refund
   OR
   NO_SHOW → Provider marks no-show, receives deposit
```

## Usage

### For Clients

**Create an Appointment**
```clarity
(contract-call? .appointment-deposit create-appointment
    provider-principal
    u1000000  ;; 1 STX deposit
    u1000     ;; scheduled-time (block height)
    "Haircut appointment")
```

**Cancel an Appointment**
```clarity
(contract-call? .appointment-deposit cancel-appointment
    u1)  ;; appointment-id
```
*Note: Must cancel at least 24 hours (by default) before scheduled time*

### For Providers

**Confirm an Appointment**
```clarity
(contract-call? .appointment-deposit confirm-appointment
    u1)  ;; appointment-id
```

**Complete an Appointment**
```clarity
(contract-call? .appointment-deposit complete-appointment
    u1)  ;; appointment-id
```
*Triggers automatic payment: 95% to provider, 5% platform fee*

**Mark a No-Show**
```clarity
(contract-call? .appointment-deposit mark-no-show
    u1)  ;; appointment-id
```
*Can only be called after scheduled time has passed*

### Read-Only Functions

**Get Appointment Details**
```clarity
(contract-call? .appointment-deposit get-appointment u1)
```

**View Your Appointments**
```clarity
(contract-call? .appointment-deposit get-user-appointments tx-sender)
```

**Check Provider Statistics**
```clarity
(contract-call? .appointment-deposit get-provider-stats provider-principal)
```

**Check Client Statistics**
```clarity
(contract-call? .appointment-deposit get-client-stats client-principal)
```

**Get Configuration**
```clarity
(contract-call? .appointment-deposit get-minimum-deposit)
(contract-call? .appointment-deposit get-platform-fee-percentage)
(contract-call? .appointment-deposit get-cancellation-deadline)
```

## Configuration Parameters

| Parameter | Default Value | Description |
|-----------|---------------|-------------|
| Minimum Deposit | 1,000,000 µSTX (1 STX) | Minimum required deposit amount |
| Platform Fee | 5% | Percentage taken by platform on completion |
| Cancellation Deadline | 86,400 blocks (~24 hours) | Minimum notice required for cancellation |

### Admin Functions

Contract owner can adjust parameters:

```clarity
;; Set minimum deposit (in microSTX)
(contract-call? .appointment-deposit set-minimum-deposit u2000000)

;; Set platform fee (0-100%)
(contract-call? .appointment-deposit set-platform-fee u3)

;; Set cancellation deadline (in blocks)
(contract-call? .appointment-deposit set-cancellation-deadline u43200)
```

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | ERR_UNAUTHORIZED | Caller not authorized for this action |
| u101 | ERR_APPOINTMENT_EXISTS | Appointment already exists |
| u102 | ERR_APPOINTMENT_NOT_FOUND | Appointment ID not found |
| u103 | ERR_INVALID_DEPOSIT | Deposit below minimum or invalid |
| u104 | ERR_APPOINTMENT_COMPLETED | Appointment already completed |
| u105 | ERR_APPOINTMENT_CANCELLED | Appointment already cancelled |
| u106 | ERR_INVALID_STATUS | Invalid status transition |
| u107 | ERR_TRANSFER_FAILED | STX transfer failed |
| u108 | ERR_INSUFFICIENT_FUNDS | Insufficient balance |
| u109 | ERR_INVALID_TIME | Invalid time/scheduling |
| u110 | ERR_TOO_LATE_TO_CANCEL | Past cancellation deadline |

## Use Cases

- **Healthcare**: Doctor appointments with deposit guarantees
- **Beauty Services**: Salon, spa, and barber appointments
- **Consulting**: Professional consultation bookings
- **Tutoring**: Educational session scheduling
- **Fitness**: Personal training appointments
- **Legal Services**: Lawyer consultation bookings
- **Home Services**: Plumber, electrician, contractor appointments

## Security Considerations

- ✅ Deposits held in contract escrow, not accessible by any party
- ✅ Time-based validations prevent gaming the system
- ✅ Role-based access control (only client can cancel, only provider can complete)
- ✅ Status checks prevent double-spending or invalid state transitions
- ✅ Transfer failures handled gracefully
- ✅ Platform fee capped at 100% maximum

## Technical Details

- **Language**: Clarity
- **Blockchain**: Stacks
- **Token**: STX (native Stacks token)
- **Lines of Code**: 286
- **Max Appointments per User**: 100 (configurable)

## Future Enhancements

- Multi-signature completion for dispute resolution
- Rating system for providers and clients
- Recurring appointment templates
- Partial refund tiers based on cancellation timing
- NFT-based appointment passes

