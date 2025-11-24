# geneKey

A token-gated access control smart contract for managing private keys required to decrypt off-chain genetic data, securing ownership rights on the Stacks blockchain ledger.

## Overview

geneKey implements a secure, blockchain-based system for controlling access to encrypted genetic data. The contract uses a fungible token (GENE) to gate access, ensuring only authorized token holders can register, manage, and access genetic data encryption keys. All ownership rights and access permissions are immutably recorded on the Stacks blockchain.

## Features

- **Token-Gated Access Control**: Requires minimum token balance (1 GENE) for data registration and access
- **Genetic Data Registry**: Secure on-chain registry for encrypted key references (IPFS CID or hash)
- **Granular Access Management**: Data owners can grant and revoke access to specific principals
- **Time-Based Access**: Support for temporary access grants with expiration dates
- **Access Level Control**: Configurable access levels for different data sensitivity
- **Key Rotation**: Update encrypted key references without losing access control history
- **Audit Trail**: Track access grants and holder statistics
- **SIP-010 Compliance**: Implements standard fungible token interface for interoperability
- **Soft Delete**: Deactivate data entries without permanent deletion
- **Owner Verification**: All sensitive operations verify data ownership

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity (version 3)
- **Epoch**: Latest

### Token Details
- **Token Name**: GeneAccessToken
- **Token Symbol**: GENE
- **Decimals**: 6
- **Minimum Balance Required**: 1,000,000 micro-tokens (1 GENE)

### Data Structures

#### Genetic Data Registry
Stores encrypted key references with metadata:
- `data-id`: Unique identifier (64-character ASCII string)
- `owner`: Principal who registered the data
- `encrypted-key-ref`: Reference to encrypted key (256-character ASCII, e.g., IPFS CID)
- `created-at`: Block height at registration
- `access-level`: Numeric access level indicator
- `is-active`: Status flag for soft deletion

#### Access Grants
Manages authorization for data access:
- `data-id`: Reference to genetic data entry
- `accessor`: Principal granted access
- `granted-at`: Block height when access was granted
- `granted-by`: Principal who granted access
- `expires-at`: Optional expiration block height
- `is-revoked`: Revocation status flag

#### Token Holder Details
Tracks user statistics:
- `registered-at`: Initial registration block height
- `total-data-entries`: Number of data entries registered
- `access-grants-given`: Number of access grants issued

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-token-holder | Insufficient token balance |
| u102 | err-insufficient-balance | Insufficient balance for transfer |
| u103 | err-data-not-found | Data ID does not exist |
| u104 | err-unauthorized | Caller not authorized for operation |
| u105 | err-already-exists | Data ID already registered |
| u106 | err-invalid-amount | Invalid token amount |
| u107 | err-access-revoked | Access has been revoked |
| u108 | err-invalid-data-id | Data ID is invalid or inactive |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Node.js](https://nodejs.org/) (v16 or later)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd geneKey
```

2. Navigate to the contract directory:
```bash
cd geneKey_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### Minting Tokens (Contract Owner Only)

```clarity
;; Mint 10 GENE tokens to a user
(contract-call? .geneKey mint u10000000 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Registering Genetic Data

```clarity
;; Register encrypted genetic data
;; Requires minimum 1 GENE token balance
(contract-call? .geneKey register-genetic-data
    "genome-sample-001"                           ;; data-id
    "QmXxxx...ipfs-hash"                         ;; encrypted-key-ref
    u3                                            ;; access-level
)
```

### Granting Access

```clarity
;; Grant access to another principal
;; Access expires at block height 1000000
(contract-call? .geneKey grant-access
    "genome-sample-001"                           ;; data-id
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; accessor
    (some u1000000)                               ;; expires-at (optional)
)
```

### Checking Access

```clarity
;; Check if a principal has access to data
(contract-call? .geneKey check-access
    "genome-sample-001"                           ;; data-id
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; accessor
)
```

### Retrieving Encrypted Key Reference

```clarity
;; Get encrypted key reference (requires valid access)
(contract-call? .geneKey get-encrypted-key-ref
    "genome-sample-001"                           ;; data-id
    tx-sender                                     ;; accessor
)
```

### Revoking Access

```clarity
;; Revoke previously granted access
(contract-call? .geneKey revoke-access
    "genome-sample-001"                           ;; data-id
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; accessor
)
```

### Key Rotation

```clarity
;; Update encrypted key reference
(contract-call? .geneKey update-encrypted-key-ref
    "genome-sample-001"                           ;; data-id
    "QmYyyy...new-ipfs-hash"                      ;; new-encrypted-key-ref
)
```

### Transferring Tokens

```clarity
;; Transfer 5 GENE tokens
(contract-call? .geneKey transfer
    u5000000                                      ;; amount
    tx-sender                                     ;; sender
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; recipient
    none                                          ;; memo (optional)
)
```

## Contract Functions Documentation

### Public Functions

#### Token Management

**mint**
```clarity
(mint (amount uint) (recipient principal)) → (response bool uint)
```
Mints new GENE tokens. Only callable by contract owner.
- **Parameters**:
  - `amount`: Number of tokens to mint (micro-tokens)
  - `recipient`: Principal receiving the tokens
- **Returns**: Success boolean or error code
- **Errors**: err-owner-only, err-invalid-amount

**transfer**
```clarity
(transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34)))) → (response bool uint)
```
Transfers tokens between principals.
- **Parameters**:
  - `amount`: Number of tokens to transfer
  - `sender`: Principal sending tokens (must be tx-sender)
  - `recipient`: Principal receiving tokens
  - `memo`: Optional transfer memo
- **Returns**: Success boolean or error code
- **Errors**: err-unauthorized, err-insufficient-balance

#### Data Management

**register-genetic-data**
```clarity
(register-genetic-data (data-id (string-ascii 64)) (encrypted-key-ref (string-ascii 256)) (access-level uint)) → (response (string-ascii 64) uint)
```
Registers a new genetic data entry with encrypted key reference.
- **Parameters**:
  - `data-id`: Unique identifier for the data
  - `encrypted-key-ref`: Reference to encrypted key (IPFS CID or hash)
  - `access-level`: Numeric access level indicator
- **Returns**: Data ID or error code
- **Errors**: err-not-token-holder, err-already-exists
- **Requirements**: Minimum 1 GENE token balance

**grant-access**
```clarity
(grant-access (data-id (string-ascii 64)) (accessor principal) (expires-at (optional uint))) → (response bool uint)
```
Grants access to genetic data for a specific principal.
- **Parameters**:
  - `data-id`: Data identifier
  - `accessor`: Principal to grant access to
  - `expires-at`: Optional expiration block height
- **Returns**: Success boolean or error code
- **Errors**: err-data-not-found, err-unauthorized, err-not-token-holder, err-invalid-data-id
- **Requirements**: Caller must be data owner, accessor must have minimum token balance

**revoke-access**
```clarity
(revoke-access (data-id (string-ascii 64)) (accessor principal)) → (response bool uint)
```
Revokes previously granted access.
- **Parameters**:
  - `data-id`: Data identifier
  - `accessor`: Principal to revoke access from
- **Returns**: Success boolean or error code
- **Errors**: err-data-not-found, err-unauthorized
- **Requirements**: Caller must be data owner

**deactivate-data**
```clarity
(deactivate-data (data-id (string-ascii 64))) → (response bool uint)
```
Deactivates a genetic data entry (soft delete).
- **Parameters**:
  - `data-id`: Data identifier to deactivate
- **Returns**: Success boolean or error code
- **Errors**: err-data-not-found, err-unauthorized
- **Requirements**: Caller must be data owner

**update-encrypted-key-ref**
```clarity
(update-encrypted-key-ref (data-id (string-ascii 64)) (new-encrypted-key-ref (string-ascii 256))) → (response bool uint)
```
Updates the encrypted key reference for key rotation.
- **Parameters**:
  - `data-id`: Data identifier
  - `new-encrypted-key-ref`: New encrypted key reference
- **Returns**: Success boolean or error code
- **Errors**: err-data-not-found, err-unauthorized, err-invalid-data-id
- **Requirements**: Caller must be data owner, data must be active

### Read-Only Functions

#### Token Information

**get-name** → `(response (string-ascii 32) uint)`
Returns the token name.

**get-symbol** → `(response (string-ascii 10) uint)`
Returns the token symbol.

**get-decimals** → `(response uint uint)`
Returns the token decimals.

**get-balance** → `(response uint uint)`
Returns the token balance for an account.

**get-total-supply** → `(response uint uint)`
Returns the total token supply.

**get-token-uri** → `(response (optional (string-utf8 256)) uint)`
Returns the token URI.

**get-min-token-balance** → `(response uint uint)`
Returns the minimum token balance required for access.

#### Access Control

**has-access-tokens**
```clarity
(has-access-tokens (account principal)) → bool
```
Checks if an account has the minimum required token balance.

**check-access**
```clarity
(check-access (data-id (string-ascii 64)) (accessor principal)) → (response bool uint)
```
Checks if a principal has valid access to specific data.
- Validates data exists and is active
- Checks ownership or access grants
- Verifies access not revoked
- Checks expiration date
- Validates accessor has minimum token balance

**get-encrypted-key-ref**
```clarity
(get-encrypted-key-ref (data-id (string-ascii 64)) (accessor principal)) → (response (string-ascii 256) uint)
```
Returns the encrypted key reference if accessor is authorized.
- **Errors**: err-unauthorized, err-data-not-found

#### Data Queries

**get-genetic-data**
```clarity
(get-genetic-data (data-id (string-ascii 64))) → (response (optional {...}) uint)
```
Returns complete genetic data registry entry.

**get-access-grant**
```clarity
(get-access-grant (data-id (string-ascii 64)) (accessor principal)) → (response (optional {...}) uint)
```
Returns access grant details for a specific data-accessor pair.

**get-holder-details**
```clarity
(get-holder-details (holder principal)) → (response (optional {...}) uint)
```
Returns token holder statistics and details.

**is-contract-owner**
```clarity
(is-contract-owner (account principal)) → (response bool uint)
```
Checks if an account is the contract owner.

## Deployment Guide

### Testnet Deployment

1. Configure your testnet wallet in Clarinet:
```bash
clarinet integrate
```

2. Deploy to testnet:
```bash
clarinet deployment generate --testnet
clarinet deployment apply --testnet
```

3. Verify deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Review and test thoroughly on testnet first

2. Update mainnet configuration:
```bash
# Edit geneKey_contract/settings/Mainnet.toml
```

3. Generate mainnet deployment plan:
```bash
clarinet deployment generate --mainnet
```

4. Review the deployment plan carefully

5. Deploy to mainnet:
```bash
clarinet deployment apply --mainnet
```

6. Verify contract deployment on [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment Steps

1. **Mint initial tokens**:
```clarity
(contract-call? .geneKey mint <initial-supply> <recipient>)
```

2. **Distribute tokens** to authorized users

3. **Set up monitoring** for contract events

4. **Document contract address** for frontend integration

## Security Notes

### Access Control

- **Token Requirement**: All data operations require minimum 1 GENE token balance
- **Ownership Verification**: Critical operations verify caller is data owner
- **No Delegation**: Token transfers must be called by token owner (tx-sender)
- **Immutable Owner**: Contract owner is set at deployment and cannot be changed

### Data Privacy

- **Off-Chain Storage**: Genetic data stored off-chain (IPFS, private storage)
- **Encrypted References**: Only encrypted key references stored on-chain
- **Access Logs**: All access grants recorded for audit trail
- **Revocation**: Access can be revoked at any time by data owner

### Best Practices

1. **Key Management**:
   - Rotate encryption keys periodically using `update-encrypted-key-ref`
   - Store encryption keys securely off-chain
   - Use strong encryption algorithms (AES-256 or better)

2. **Access Control**:
   - Set appropriate expiration dates for temporary access
   - Regularly audit access grants
   - Revoke access immediately when no longer needed
   - Use access levels to implement tiered permissions

3. **Token Distribution**:
   - Implement vesting schedules if appropriate
   - Monitor token holder balances
   - Maintain minimum balance requirements

4. **Data Management**:
   - Use unique, unpredictable data IDs
   - Deactivate data when no longer needed
   - Maintain off-chain backups of encrypted data
   - Document data-id to off-chain storage mapping

### Known Limitations

- **Block Height Expiration**: Uses block height for expiration (not timestamp)
- **No Access History**: Cannot query historical access (only current state)
- **Fixed Minimum Balance**: Minimum token requirement is constant
- **No Batch Operations**: Must process data entries individually
- **ASCII Limitations**: Data IDs and references limited to ASCII characters

### Audit Recommendations

- Verify all token balances before critical operations
- Monitor access grant patterns for unusual activity
- Regularly review holder statistics
- Implement additional off-chain monitoring for access patterns
- Conduct periodic security audits of both on-chain and off-chain components

## Architecture

### System Flow

1. **Token Distribution**: Contract owner mints GENE tokens to authorized users
2. **Data Registration**: Token holders register encrypted key references on-chain
3. **Access Management**: Data owners grant access to specific principals
4. **Key Retrieval**: Authorized principals retrieve encrypted key references
5. **Off-Chain Decryption**: Users decrypt genetic data using retrieved keys off-chain

### Integration Pattern

```
User Application
      |
      v
geneKey Contract (Stacks)
      |
      v
Encrypted Key Reference
      |
      v
Off-Chain Storage (IPFS/Private)
      |
      v
Encrypted Genetic Data
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

Copyright and license information should be added here.

## Support

For questions, issues, or feature requests:
- Open an issue on GitHub
- Review existing documentation
- Check Clarity language documentation: https://docs.stacks.co/clarity

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language.
