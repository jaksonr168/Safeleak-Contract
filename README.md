# 🔐 Safeleak - Whistleblower Vault

> **Secure encrypted document storage with time-delayed reveal functionality for whistleblowers and sensitive information sharing** 🕵️‍♂️

## 🌟 Overview

Safeleak is a decentralized vault system built on Stacks blockchain that allows users to store encrypted documents with automatic reveal capabilities after a specified time delay. Perfect for whistleblowers, journalists, and anyone needing secure, time-locked information sharing.

## ✨ Key Features

- 🔒 **Encrypted Storage**: Store sensitive documents with client-side encryption
- ⏰ **Time-Delayed Reveals**: Set automatic reveal times for your vaults
- 🔑 **Access Control**: Grant specific users access to your vaults
- 🚨 **Emergency Reveal**: Vault creators can reveal content early if needed
- 👥 **Multi-User Support**: Share access with trusted parties
- ⏸️ **Admin Controls**: Contract pause/unpause functionality

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
git clone <your-repo>
cd safeleak
clarinet check
```

## 📖 Usage Guide

### Creating a Vault

```clarity
(contract-call? .Safeleak create-vault 
  "encrypted-document-data-here" 
  u1000  ;; reveal after 1000 blocks (~7 days)
  "Confidential Report #1"
)
```

### Revealing a Vault

```clarity
(contract-call? .Safeleak reveal-vault 
  u1  ;; vault ID
  "decryption-key-here"
)
```

### Granting Access

```clarity
(contract-call? .Safeleak grant-vault-access 
  u1  ;; vault ID
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; user address
)
```

### Reading Vault Information

```clarity
(contract-call? .Safeleak get-vault-public-info u1)
(contract-call? .Safeleak get-vault-data u1)
```

## 🔧 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `create-vault` | Create new encrypted vault | `encrypted-data`, `reveal-delay`, `title` |
| `reveal-vault` | Reveal vault with decryption key | `vault-id`, `reveal-key` |
| `grant-vault-access` | Give user access to vault | `vault-id`, `user` |
| `revoke-vault-access` | Remove user access | `vault-id`, `user` |
| `emergency-reveal` | Creator emergency reveal | `vault-id`, `reveal-key` |

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-vault` | Get complete vault data | Vault object |
| `get-vault-public-info` | Get public vault information | Public vault data |
| `can-reveal-vault` | Check if vault can be revealed | Boolean |
| `is-vault-revealed` | Check if vault is revealed | Boolean |

## 🛡️ Security Features

- ✅ **Access Control**: Only vault creators can manage access
- ✅ **Time Locks**: Prevents premature reveals
- ✅ **Encryption**: All sensitive data stored encrypted
- ✅ **Emergency Controls**: Admin pause functionality
- ✅ **Input Validation**: Comprehensive parameter checking

## 📊 Error Codes

| Code | Description |
|------|-------------|
| `u100` | Unauthorized access |
| `u101` | Vault not found |
| `u102` | Already exists |
| `u103` | Invalid reveal time |
| `u104` | Too early to reveal |
| `u105` | Already revealed |
| `u106` | Invalid key |

## 🧪 Testing

```bash
clarinet test
```

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🔗 Links

- [Stacks Documentation](https://docs.stacks.co/)
- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)

---

