# StreamFlow - Continuous Payment Streaming Protocol

## Overview

StreamFlow is a revolutionary smart contract protocol built on the Stacks blockchain that enables continuous, automated payment streams between parties. Instead of manual recurring payments, StreamFlow creates a "money stream" that flows automatically at predetermined intervals.

## 🌊 What is StreamFlow?

StreamFlow allows users to set up automated payment streams that continuously flow from sender to receiver. Think of it as turning payments into a flowing river rather than individual transactions - perfect for subscriptions, salaries, grants, and any recurring financial obligations.

## ✨ Key Features

- **Automated Money Streams**: Set it and forget it - payments flow automatically
- **Flexible Frequencies**: Configure any payment interval (minimum 1 day)
- **Stream Control**: Freeze, unfreeze, or terminate streams anytime
- **Transparent Tracking**: Full visibility of stream history and totals
- **Low Protocol Fee**: Only 0.5% commission per release
- **Bulk Operations**: Process multiple streams efficiently

## 📋 Stream States

Streams can exist in three states:

- **FLOWING (1)**: Active and releasing payments on schedule
- **FROZEN (2)**: Temporarily paused by sender
- **TERMINATED (3)**: Permanently stopped

## 🚀 Core Functions

### For Senders

#### `initiate-stream`
Creates a new payment stream.
```clarity
(initiate-stream receiver-principal amount frequency-in-blocks)
```

#### `freeze-stream`
Temporarily pauses an active stream.
```clarity
(freeze-stream stream-id)
```

#### `unfreeze-stream`
Resumes a frozen stream.
```clarity
(unfreeze-stream stream-id)
```

#### `terminate-stream`
Permanently stops a stream.
```clarity
(terminate-stream stream-id)
```

### For Anyone

#### `release-stream`
Processes a due stream payment (can be called by anyone).
```clarity
(release-stream stream-id)
```

#### `bulk-release-streams`
Processes multiple streams in one transaction.
```clarity
(bulk-release-streams (list stream-id-1 stream-id-2 ...))
```

### Read-Only Functions

- `get-stream`: Retrieve stream details
- `get-user-streams`: Get all streams for a user
- `is-stream-ready`: Check if stream is due for release
- `get-stream-counter`: Total streams created
- `get-protocol-commission`: Current commission rate
- `get-protocol-treasury`: Protocol treasury balance

## 💡 Use Cases

- **Payroll**: Stream salaries to employees continuously
- **Subscriptions**: Automate recurring subscription payments
- **Grants**: Distribute funding over time automatically
- **Rent**: Set up automatic rent payments
- **Allowances**: Create scheduled allowance distributions

## 🔧 Technical Details

- **Minimum Frequency**: 144 blocks (~1 day)
- **Protocol Commission**: 50 basis points (0.5%)
- **Max Streams Per User**: 100
- **Bulk Operation Limit**: 20 streams per transaction

## 🛡️ Security Features

- Sender-only control over stream management
- Balance verification before each release
- State validation to prevent invalid operations
- Immutable stream records with full audit trail

## 📊 Stream Data Structure

Each stream contains:
- Sender and receiver addresses
- Payment value and frequency
- Next release block height
- Current state
- Total amount streamed
- Release count
- Initiation timestamp

## 🎯 Getting Started

1. Deploy the StreamFlow contract
2. Call `initiate-stream` with recipient, amount, and frequency
3. Streams automatically become ready for release at scheduled intervals
4. Anyone can call `release-stream` when a stream is due
5. Manage your streams with freeze/unfreeze/terminate functions

## ⚡ Gas Optimization

Use `bulk-release-streams` to process multiple due streams in a single transaction, significantly reducing gas costs for stream processors.

## 🔐 Admin Functions

Only the protocol admin can:
- Update protocol commission (max 10%)
- Withdraw from protocol treasury

## 📝 Event Logging

StreamFlow emits events for:
- Stream initiations
- Stream releases
- All events include relevant details and block heights

---

**Built with ❤️ for the Stacks ecosystem**