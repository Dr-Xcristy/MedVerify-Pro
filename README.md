# MedVerify-Pro

## MedVerify Credentials Smart Contract

A decentralized medical credentialing system built on the Stacks blockchain using Clarity smart contracts. This contract enables authorized healthcare organizations to issue, manage, and verify medical credentials as non-fungible tokens (NFTs).

## Overview

MedVerify provides a transparent, immutable, and verifiable system for managing medical credentials such as licenses, certifications, and qualifications. Healthcare professionals can hold these credentials as NFTs, and any third party can verify their authenticity on-chain.

## Features

### Core Functionality

- **Issuer Registration**: Contract owner can register authorized credential issuers (medical boards, educational institutions, etc.)
- **Credential Issuance**: Registered issuers can mint credential NFTs to healthcare professionals
- **Credential Verification**: Public verification of credential status, validity, and authenticity
- **Credential Revocation**: Issuers can revoke credentials when necessary
- **Fee Mechanism**: STX-based fee system for credential issuance
- **Treasury Management**: Secure collection and withdrawal of issuance fees

### Security Features

- Role-based access control (Contract Owner, Issuers, Holders)
- Comprehensive validation checks
- Zero-address protection
- Status tracking (Active, Revoked, Expired)

## Contract Structure

### NFT Token

```clarity
(define-non-fungible-token medical-credential uint)
```

Each credential is a unique NFT identified by a sequential uint ID.

### Data Structures

#### Credential Issuers Map
```clarity
{
  name: (string-ascii 256),          // Organization name
  website-hash: (string-ascii 256),  // IPFS hash of issuer profile
  registration-date: uint            // Registration timestamp
}
```

#### Medical Credentials Map
```clarity
{
  issuer: principal,                    // Issuing organization
  holder: principal,                    // Credential holder
  title-hash: (string-ascii 256),       // IPFS hash of credential title
  description-hash: (string-ascii 256), // IPFS hash of description
  issue-date: uint,                     // Issuance timestamp
  expiration-date: uint,                // Expiration (u0 if none)
  status: uint                          // 0=Active, 1=Revoked, 2=Expired
}
```

## Public Functions

### Admin Functions

#### `register-issuer`
Registers a new credential issuer (Contract Owner only).

**Parameters:**
- `issuer-address`: Principal address of the issuer
- `name`: Organization name (max 256 characters)
- `website-hash`: IPFS hash of issuer's profile
- `current-timestamp`: Current Unix timestamp

**Returns:** `(response bool uint)`

**Example:**
```clarity
(contract-call? .medverify-credentials register-issuer 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "Medical Board of California"
  "QmX7g8h2f3k4l5m6n7o8p9q0r1s2t3u4v5w6x7y8z9a0b"
  u1700000000)
```

#### `remove-issuer`
Removes a registered issuer (Contract Owner only).

**Parameters:**
- `issuer-address`: Principal address of the issuer to remove

**Returns:** `(response bool uint)`

#### `withdraw-fees`
Withdraws collected fees from treasury (Contract Owner only).

**Parameters:**
- `amount`: Amount of STX to withdraw (in microSTX)

**Returns:** `(response bool uint)`

### Issuer Functions

#### `issue-credential`
Issues a new medical credential NFT (Registered Issuers only).

**Parameters:**
- `holder-address`: Principal address of the credential recipient
- `title-hash`: IPFS hash of credential title (e.g., "MD License")
- `description-hash`: IPFS hash of credential details
- `expiration-date`: Unix timestamp of expiration (u0 for no expiration)
- `current-timestamp`: Current Unix timestamp

**Fee:** 1 STX (1,000,000 microSTX)

**Returns:** `(response uint uint)` - The new credential ID

**Example:**
```clarity
(contract-call? .medverify-credentials issue-credential
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  "QmCredentialTitleHash123"
  "QmCredentialDescriptionHash456"
  u1735689600
  u1700000000)
```

#### `revoke-credential`
Revokes an active credential (Original Issuer only).

**Parameters:**
- `credential-id`: ID of the credential to revoke

**Returns:** `(response bool uint)`

### Holder Functions

#### `transfer`
Transfers credential NFT ownership.

**Parameters:**
- `credential-id`: ID of the credential
- `sender`: Current owner's address
- `recipient`: New owner's address

**Returns:** `(response bool uint)`

**Note:** While NFT ownership transfers, the credential metadata (holder field) remains unchanged to preserve the original recipient's record.

## Read-Only Functions

### `get-issuer-info`
Retrieves information about a registered issuer.

**Parameters:**
- `issuer-address`: Principal address of the issuer

**Returns:** `(response (optional {...}) uint)`

### `get-credential-metadata`
Retrieves metadata for a specific credential.

**Parameters:**
- `credential-id`: ID of the credential

**Returns:** `(response (optional {...}) uint)`

### `get-owner`
Gets the current NFT owner of a credential.

**Parameters:**
- `credential-id`: ID of the credential

**Returns:** `(response (optional principal) uint)`

### `is-registered-issuer`
Checks if an address is a registered issuer.

**Parameters:**
- `address`: Principal address to check

**Returns:** `(response bool uint)`

### `get-credential-id-counter`
Returns the current credential ID counter.

**Returns:** `(response uint uint)`

### `get-treasury-balance`
Returns the current treasury balance.

**Returns:** `(response uint uint)`

### `verify-credential`
Verifies if a credential is currently valid (active and not expired).

**Parameters:**
- `credential-id`: ID of the credential
- `current-timestamp`: Current Unix timestamp

**Returns:** `(response bool uint)`

**Example:**
```clarity
(contract-call? .medverify-credentials verify-credential u1 u1700000000)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u3001 | ERR-NOT-AUTHORIZED | Unauthorized access attempt |
| u3002 | ERR-INVALID-ISSUER | Invalid issuer data |
| u3003 | ERR-ISSUER-ALREADY-REGISTERED | Issuer already exists |
| u3004 | ERR-ISSUER-NOT-REGISTERED | Issuer not found |
| u3005 | ERR-CREDENTIAL-NOT-FOUND | Credential does not exist |
| u3006 | ERR-CREDENTIAL-ALREADY-EXISTS | Credential ID conflict |
| u3007 | ERR-INVALID-CREDENTIAL-DATA | Invalid credential data |
| u3008 | ERR-INSUFFICIENT-FUNDS | Insufficient STX balance |
| u3009 | ERR-ZERO-ADDRESS-NOT-ALLOWED | Invalid zero address |
| u3010 | ERR-INVALID-TITLE-HASH | Empty or invalid title hash |
| u3011 | ERR-INVALID-DESCRIPTION-HASH | Empty or invalid description hash |
| u3012 | ERR-CREDENTIAL-ALREADY-REVOKED | Credential already revoked |
| u3013 | ERR-CREDENTIAL-NOT-REVOKED | Credential is not revoked |
| u3014 | ERR-CANNOT-UPDATE-ISSUED-CREDENTIAL | Cannot modify issued credential |
| u3015 | ERR-INVALID-TRANSFER | Invalid transfer parameters |

## Constants

- **ISSUANCE-FEE-STX**: `u1000000` (1 STX)
- **CONTRACT-OWNER**: Deployer's address
- **CREDENTIAL-STATUS-ACTIVE**: `u0`
- **CREDENTIAL-STATUS-REVOKED**: `u1`
- **CREDENTIAL-STATUS-EXPIRED**: `u2`

## Deployment

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v0.31.1 or higher
- Stacks wallet with STX for deployment

### Local Testing

1. Clone the repository
2. Run Clarinet checks:
```bash
clarinet check
```

3. Run tests:
```bash
clarinet test
```

4. Start local console:
```bash
clarinet console
```

### Deployment to Testnet

```bash
clarinet deploy --testnet
```

### Deployment to Mainnet

```bash
clarinet deploy --mainnet
```

## Usage Example

### Complete Workflow

```clarity
;; 1. Contract Owner registers an issuer
(contract-call? .medverify-credentials register-issuer 
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "American Medical Association"
  "QmAMAProfileHash"
  u1700000000)

;; 2. Issuer issues a credential
(contract-call? .medverify-credentials issue-credential
  'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
  "QmMDLicenseHash"
  "QmMDDetailsHash"
  u1735689600
  u1700000000)

;; 3. Anyone can verify the credential
(contract-call? .medverify-credentials verify-credential u1 u1700000000)

;; 4. Check credential metadata
(contract-call? .medverify-credentials get-credential-metadata u1)

;; 5. Issuer can revoke if necessary
(contract-call? .medverify-credentials revoke-credential u1)
```

## Integration with IPFS

This contract uses IPFS hashes to store credential details off-chain, ensuring:

- **Scalability**: Large documents don't bloat the blockchain
- **Privacy**: Sensitive details can be encrypted
- **Immutability**: IPFS content addressing ensures data integrity

### Example IPFS Structure

**Title Hash Content:**
```json
{
  "type": "Medical License",
  "specialty": "Cardiology",
  "level": "Board Certified"
}
```

**Description Hash Content:**
```json
{
  "licensee": "Dr. Jane Smith",
  "license_number": "MD123456",
  "issuing_body": "American Board of Internal Medicine",
  "requirements": "Completed residency and passed board exams",
  "verification_url": "https://verify.abim.org/MD123456"
}
```

## Security Considerations

1. **Access Control**: Only contract owner can register/remove issuers
2. **Fee Protection**: Issuers must have sufficient STX balance before issuance
3. **Revocation Rights**: Only the original issuer can revoke their credentials
4. **Zero Address**: Contract prevents minting to or transferring to invalid addresses
5. **Immutable Records**: Once issued, credential metadata cannot be altered (only status changes)

## Best Practices

### For Issuers
- Verify holder identity before issuing credentials
- Use standardized IPFS hash formats
- Set appropriate expiration dates
- Document revocation reasons off-chain

### For Holders
- Keep your Stacks wallet secure
- Regularly verify credential status
- Understand that transfers don't change the original holder metadata

### For Verifiers
- Always use `verify-credential` for current status
- Check expiration dates
- Verify issuer registration status
- Cross-reference with issuer's official records

## Future Enhancements

- Multi-signature support for credential issuance
- Credential renewal mechanism
- Batch issuance for efficiency
- Endorsement system (credentials endorsed by multiple issuers)
- Integration with decentralized identity standards (DID)
- Upgrade mechanism for contract improvements

## License

MIT License - See LICENSE file for details

## Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure `clarinet check` passes
5. Submit a pull request

## Support

For issues, questions, or contributions:
- GitHub Issues: [Project Repository]
- Documentation: [Project Wiki]
- Community: [Discord/Telegram]

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contracts. Special thanks to the Stacks community for their support and guidance.

---

**Disclaimer**: This smart contract is provided as-is for educational and development purposes. Conduct thorough security audits before deploying to production. The authors assume no liability for any issues arising from the use of this contract.