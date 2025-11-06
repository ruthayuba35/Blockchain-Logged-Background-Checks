# 🔗 Blockchain-Logged Background Checks

A decentralized solution for immutable background check verification on the Stacks blockchain.

## 📋 Overview

This smart contract enables verified employers and institutions to upload background check completions immutably to the blockchain. The system ensures transparency, prevents fraud, and provides a permanent record of background verification.

## ✨ Features

- 🏢 **Employer Registration**: Institutions can register and get verified
- 📄 **Background Check Submission**: Verified employers can submit immutable background checks
- 🔍 **Verification System**: Anyone can verify the authenticity of background checks
- 📊 **Status Tracking**: Track check statuses (passed/failed/pending)
- ⏰ **Expiry Management**: Background checks include expiry dates
- 🔒 **Immutable Records**: All data is permanently stored on the blockchain

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

1. Clone the repository
2. Navigate to the project directory
3. Run `clarinet check` to verify the contract

## 📖 Usage

### 1. Register as an Employer 🏢

```clarity
(contract-call? .blockchain-logged-background-checks register-employer "Company Name" "Private Company")
```

### 2. Get Verified (Contract Owner Only) ✅

```clarity
(contract-call? .blockchain-logged-background-checks verify-employer 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### 3. Submit Background Check 📋

```clarity
(contract-call? .blockchain-logged-background-checks submit-background-check
  "John Doe"
  "ID123456"
  "Criminal Background"
  "passed"
  u1000
  u2000
  "Clean background check completed"
)
```

### 4. Verify Background Check 🔍

```clarity
(contract-call? .blockchain-logged-background-checks verify-background-check u1)
```

### 5. Update Check Status 📝

```clarity
(contract-call? .blockchain-logged-background-checks update-background-check-status u1 "passed")
```

## 🔧 Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-employer` | Get employer information |
| `get-background-check` | Get background check details |
| `get-subject-checks` | Get all checks for a subject |
| `is-employer-verified` | Check if employer is verified |
| `verify-background-check` | Verify check authenticity |
| `get-total-checks` | Get total number of checks |
| `is-check-expired` | Check if background check is expired |

## 📊 Data Structures

### Employer
- Name and institution type
- Registration block height
- Verification status

### Background Check
- Subject information
- Employer details
- Check type and status
- Completion and expiry dates
- Additional details

## 🛡️ Security Features

- Only verified employers can submit checks
- Immutable records once submitted
- Contract owner controls verification
- Status validation ensures data integrity

## 🔗 Contract Functions

### Public Functions
- `register-employer` - Register as an employer
- `verify-employer` - Verify an employer (owner only)
- `submit-background-check` - Submit a new background check
- `update-background-check-status` - Update check status

### Read-Only Functions
- `get-employer` - Retrieve employer data
- `get-background-check` - Get check details
- `verify-background-check` - Verify check authenticity
- `get-subject-checks` - Get all checks for a subject

## 📝 Status Types

- `passed` - Background check passed
- `failed` - Background check failed
- `pending` - Background check in progress

## 🎯 Use Cases

- 💼 **Employment Verification**: Companies verify employee backgrounds
- 🏫 **Educational Institutions**: Schools verify student records
- 🏠 **Rental Applications**: Landlords verify tenant backgrounds
- 🏥 **Healthcare**: Medical institutions verify staff credentials
- 🛡️ **Security Clearances**: Government agencies verify clearances

## 🤝 Contributing

Feel free to submit issues and enhancement requests!

## 📄 License

This project is open source and available under the MIT License.
