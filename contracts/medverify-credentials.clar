;; medverify-credentials.clar
;; A Clarity smart contract for Decentralized Medical Credentialing (DMC) on Stacks.
;; This contract allows authorized entities to issue verifiable, non-fungible tokens (NFTs)
;; representing medical credentials (e.g., licenses, certifications) to healthcare professionals.
;; Professionals can then manage and present these credentials, and any third party can
;; verify their authenticity on-chain. This contract includes a fee mechanism for issuance.

;; --- Traits ---
;; Defines an NFT trait for compatibility with existing NFT standards.
(define-non-fungible-token medical-credential uint)

;; --- Constants ---

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u3001))
(define-constant ERR-INVALID-ISSUER (err u3002))
(define-constant ERR-ISSUER-ALREADY-REGISTERED (err u3003))
(define-constant ERR-ISSUER-NOT-REGISTERED (err u3004))
(define-constant ERR-CREDENTIAL-NOT-FOUND (err u3005))
(define-constant ERR-CREDENTIAL-ALREADY-EXISTS (err u3006))
(define-constant ERR-INVALID-CREDENTIAL-DATA (err u3007))
(define-constant ERR-INSUFFICIENT-FUNDS (err u3008))
(define-constant ERR-ZERO-ADDRESS-NOT-ALLOWED (err u3009))
(define-constant ERR-INVALID-TITLE-HASH (err u3010))
(define-constant ERR-INVALID-DESCRIPTION-HASH (err u3011))
(define-constant ERR-CREDENTIAL-ALREADY-REVOKED (err u3012))
(define-constant ERR-CREDENTIAL-NOT-REVOKED (err u3013))
(define-constant ERR-CANNOT-UPDATE-ISSUED-CREDENTIAL (err u3014))
(define-constant ERR-INVALID-TRANSFER (err u3015))

;; Fee settings
(define-constant ISSUANCE-FEE-STX u1000000) ;; 1 STX token (1 STX = 1,000,000 uSTX)
(define-constant CONTRACT-OWNER tx-sender) ;; Initial deployer

;; Credential Statuses
(define-constant CREDENTIAL-STATUS-ACTIVE u0)
(define-constant CREDENTIAL-STATUS-REVOKED u1)
(define-constant CREDENTIAL-STATUS-EXPIRED u2) ;; For future extension

;; --- Data Maps and Variables ---

;; Map: credential-issuers
;; Stores information about authorized credential issuers.
(define-map credential-issuers principal {
  name: (string-ascii 256),
  website-hash: (string-ascii 256),
  registration-date: uint
})

;; Map: medical-credentials
;; Stores metadata for each issued medical credential NFT.
(define-map medical-credentials uint {
  issuer: principal,
  holder: principal,
  title-hash: (string-ascii 256),
  description-hash: (string-ascii 256),
  issue-date: uint,
  expiration-date: uint,
  status: uint
})

;; Unique ID counter for credentials
(define-data-var credential-id-counter uint u0)

;; Treasury balance
(define-data-var current-treasury-balance uint u0)

;; --- Private Helper Functions ---

(define-private (is-credential-issuer (address principal))
  (is-some (map-get? credential-issuers address))
)

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-valid-string (str (string-ascii 256)))
  (> (len str) u0)
)

;; --- Public Functions (Issuer and Admin) ---

;; @desc Registers a new credential issuer. Only the contract owner can register.
;; @param issuer-address principal - The address of the entity to register as an issuer.
;; @param name (string-ascii 256) - The official name of the issuing organization.
;; @param website-hash (string-ascii 256) - IPFS hash of the issuer's official website/profile.
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if registered, or an error.
(define-public (register-issuer 
  (issuer-address principal)
  (name (string-ascii 256))
  (website-hash (string-ascii 256))
  (current-timestamp uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq issuer-address (as-contract tx-sender))) ERR-ZERO-ADDRESS-NOT-ALLOWED)
    (asserts! (is-none (map-get? credential-issuers issuer-address)) ERR-ISSUER-ALREADY-REGISTERED)
    (asserts! (is-valid-string name) ERR-INVALID-ISSUER)
    (asserts! (is-valid-string website-hash) ERR-INVALID-ISSUER)

    (map-set credential-issuers issuer-address {
      name: name,
      website-hash: website-hash,
      registration-date: current-timestamp
    })
    (ok true)
  )
)

;; @desc Removes a credential issuer. Only the contract owner can remove.
;; @param issuer-address principal - The address of the issuer to remove.
;; @returns (response bool uint) - OK true if removed, or an error.
(define-public (remove-issuer (issuer-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? credential-issuers issuer-address)) ERR-ISSUER-NOT-REGISTERED)

    (map-delete credential-issuers issuer-address)
    (ok true)
  )
)

;; @desc Issues a new medical credential (NFT) to a healthcare professional.
;; Only registered issuers can call this. Requires an STX fee.
;; @param holder-address principal - The address of the professional receiving the credential.
;; @param title-hash (string-ascii 256) - IPFS hash of the credential title/type.
;; @param description-hash (string-ascii 256) - IPFS hash of detailed credential description.
;; @param expiration-date uint - Expiration timestamp (u0 if none).
;; @param current-timestamp uint - Current timestamp.
;; @returns (response uint uint) - OK with the new credential ID, or an error.
(define-public (issue-credential 
  (holder-address principal)
  (title-hash (string-ascii 256))
  (description-hash (string-ascii 256))
  (expiration-date uint)
  (current-timestamp uint))
  (let
    (
      (new-credential-id (+ (var-get credential-id-counter) u1))
    )
    (asserts! (is-credential-issuer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq holder-address (as-contract tx-sender))) ERR-ZERO-ADDRESS-NOT-ALLOWED)
    (asserts! (is-valid-string title-hash) ERR-INVALID-TITLE-HASH)
    (asserts! (is-valid-string description-hash) ERR-INVALID-DESCRIPTION-HASH)
    (asserts! (>= (stx-get-balance tx-sender) ISSUANCE-FEE-STX) ERR-INSUFFICIENT-FUNDS)

    ;; Transfer issuance fee to contract
    (try! (stx-transfer? ISSUANCE-FEE-STX tx-sender (as-contract tx-sender)))
    (var-set current-treasury-balance (+ (var-get current-treasury-balance) ISSUANCE-FEE-STX))

    ;; Mint the NFT
    (try! (nft-mint? medical-credential new-credential-id holder-address))

    ;; Store credential metadata
    (map-set medical-credentials new-credential-id {
      issuer: tx-sender,
      holder: holder-address,
      title-hash: title-hash,
      description-hash: description-hash,
      issue-date: current-timestamp,
      expiration-date: expiration-date,
      status: CREDENTIAL-STATUS-ACTIVE
    })

    ;; Update counter
    (var-set credential-id-counter new-credential-id)
    (ok new-credential-id)
  )
)

;; @desc Revokes an active medical credential. Only the original issuer can revoke.
;; @param credential-id uint - The ID of the credential to revoke.
;; @returns (response bool uint) - OK true if revoked, or an error.
(define-public (revoke-credential (credential-id uint))
  (let
    (
      (credential-info (unwrap! (map-get? medical-credentials credential-id) ERR-CREDENTIAL-NOT-FOUND))
    )
    (asserts! (is-eq (get issuer credential-info) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status credential-info) CREDENTIAL-STATUS-ACTIVE) ERR-CREDENTIAL-ALREADY-REVOKED)

    (map-set medical-credentials credential-id (merge credential-info {
      status: CREDENTIAL-STATUS-REVOKED
    }))
    (ok true)
  )
)

;; @desc Withdraws funds from the contract treasury. Only the contract owner.
;; @param amount uint - The amount of STX to withdraw.
;; @returns (response bool uint) - OK true if withdrawal successful, or an error.
(define-public (withdraw-fees (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (>= (var-get current-treasury-balance) amount) ERR-INSUFFICIENT-FUNDS)

    (var-set current-treasury-balance (- (var-get current-treasury-balance) amount))
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
    (ok true)
  )
)

;; --- Public Functions (Holder) ---

;; @desc Transfers ownership of a medical credential NFT.
;; Note: This transfers the NFT, but the metadata still reflects the original holder/issuer.
;; @param credential-id uint - The ID of the credential to transfer.
;; @param sender principal - The current owner of the NFT.
;; @param recipient principal - The new owner of the NFT.
;; @returns (response bool uint) - OK true if transferred, or an error.
(define-public (transfer 
  (credential-id uint) 
  (sender principal) 
  (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq recipient (as-contract tx-sender))) ERR-INVALID-TRANSFER)
    (try! (nft-transfer? medical-credential credential-id sender recipient))
    (ok true)
  )
)

;; --- Read-Only Functions ---

;; @desc Retrieves information about a registered issuer.
;; @param issuer-address principal - The address of the issuer.
;; @returns (response (optional {name: (string-ascii 256), website-hash: (string-ascii 256), registration-date: uint}) uint)
(define-read-only (get-issuer-info (issuer-address principal))
  (ok (map-get? credential-issuers issuer-address))
)

;; @desc Retrieves metadata for a specific medical credential.
;; @param credential-id uint - The ID of the credential.
;; @returns (response (optional {...}) uint)
(define-read-only (get-credential-metadata (credential-id uint))
  (ok (map-get? medical-credentials credential-id))
)

;; @desc Retrieves the owner of a medical credential NFT.
;; @param credential-id uint - The ID of the credential.
;; @returns (response (optional principal) uint) - OK with the owner address, or an error.
(define-read-only (get-owner (credential-id uint))
  (ok (nft-get-owner? medical-credential credential-id))
)

;; @desc Checks if an address is a registered issuer.
;; @param address principal - The address to check.
;; @returns (response bool uint)
(define-read-only (is-registered-issuer (address principal))
  (ok (is-credential-issuer address))
)

;; @desc Retrieves the current credential ID counter.
;; @returns (response uint uint)
(define-read-only (get-credential-id-counter)
  (ok (var-get credential-id-counter))
)

;; @desc Retrieves the current balance of the contract treasury.
;; @returns (response uint uint)
(define-read-only (get-treasury-balance)
  (ok (var-get current-treasury-balance))
)

;; @desc Verifies if a credential is currently valid (active and not expired).
;; @param credential-id uint - The ID of the credential to verify.
;; @param current-timestamp uint - Current timestamp for expiration check.
;; @returns (response bool uint)
(define-read-only (verify-credential (credential-id uint) (current-timestamp uint))
  (match (map-get? medical-credentials credential-id)
    credential-info
      (ok (and 
        (is-eq (get status credential-info) CREDENTIAL-STATUS-ACTIVE)
        (or 
          (is-eq (get expiration-date credential-info) u0)
          (>= (get expiration-date credential-info) current-timestamp)
        )
      ))
    (ok false)
  )
)