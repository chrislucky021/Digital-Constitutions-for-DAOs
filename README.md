# 📜 DAO Constitution Smart Contract

A decentralized governance system for managing community-driven constitutions and bylaws through blockchain-based voting mechanisms.

## 🌟 Features

- **📋 Constitution Management**: Create and maintain digital constitution articles
- **🗳️ Democratic Voting**: Community-driven proposal and voting system  
- **✏️ Amendment Process**: Propose and vote on constitutional amendments
- **👥 Member Management**: DAO membership with voting power allocation
- **⏰ Time-bound Proposals**: Automatic proposal expiration system
- **🔒 Secure Governance**: Transparent and immutable decision-making

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
clarinet new dao-constitution-project
```

```bash
cd dao-constitution-project
```

Copy the contract code into `contracts/dao-constitution.clar`

### Testing

```bash
clarinet console
```

## 📖 Usage

### Join the DAO

```clarity
(contract-call? .dao-constitution join-dao)
```

### Create Constitution Article

```clarity
(contract-call? .dao-constitution add-constitution-article 
  "Article I: Purpose" 
  "This DAO exists to govern decentralized protocols through community consensus.")
```

### Propose Amendment

```clarity
(contract-call? .dao-constitution propose-amendment 
  u1 
  "Article I: Updated Purpose" 
  "This DAO exists to govern and innovate decentralized protocols through community consensus.")
```

### Vote on Proposal

```clarity
(contract-call? .dao-constitution vote-on-proposal u1 true)
```

### Execute Approved Proposal

```clarity
(contract-call? .dao-constitution execute-proposal u1)
```

## 🔍 Read-Only Functions

### Get Constitution Article
```clarity
(contract-call? .dao-constitution get-constitution-article u1)
```

### Get Proposal Details
```clarity
(contract-call? .dao-constitution get-proposal u1)
```

### Check Member Status
```clarity
(contract-call? .dao-constitution get-member-info 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Get Voting Parameters
```clarity
(contract-call? .dao-constitution get-voting-parameters)
```

## ⚙️ Configuration

### Update Voting Parameters (Owner Only)
```clarity
(contract-call? .dao-constitution update-voting-parameters u5 u2880)
```

### Update Member Voting Power (Owner Only)
```clarity
(contract-call? .dao-constitution update-member-voting-power 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u3)
```

## 🏗️ Architecture

- **Constitution Articles**: Stored with metadata and versioning
- **Proposals**: Time-bound voting mechanisms for changes
- **Member Registry**: Tracks voting power and participation
- **Vote Tracking**: Immutable record of all voting decisions

## 🛡️ Security Features

- Member authorization checks
- Proposal expiration mechanisms  
- Double-voting prevention
- Minimum vote thresholds
- Owner-only administrative functions

## 📊 Default Parameters

- **Minimum Votes Required**: 3
- **Voting Period**: 1440 blocks (~10 days)
- **Default Voting Power**: 1 per member

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Test thoroughly with Clarinet
4. Submit pull request

## 📄 License

MIT License - Build the future of decentralized governance! 🚀
```

**Git Commit Message:**
```
feat: implement DAO constitution smart contract with voting governance
