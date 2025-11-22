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
(define-constant ERR-INVALID-TITLE_HASH (err u3010))
(define-constant ERR-INVALID-DESCRIPTION_HASH (err u3011))
(define-constant ERR-CREDENTIAL-ALREADY-REVOKED (err u3012))
(define-constant ERR-CREDENTIAL-NOT-REVOKED (err u3013))
(define-constant ERR-CANNOT-UPDATE-ISSUED-CREDENTIAL (err u3014))

;; Fee settings
(define-constant ISSUANCE-FEE-STX u1000000) ;; 1 STX token (1 STX = 1,000,000 uSTX)
(define-constant ADMIN-ADDRESS tx-sender) ;; Placeholder for initial deployer or multi-sig

;; Credential Statuses
(define-constant CREDENTIAL-STATUS-ACTIVE u0)
(define-constant CREDENTIAL-STATUS-REVOKED u1)
(define-constant CREDENTIAL-STATUS-EXPIRED u2) ;; For future extension

;; --- Data Maps and Variables ---

;; Map: credential-issuers
;; Stores information about authorized credential issuers.
;; Key: (issuer-address principal)
;; Value: {
;;   name: (string-ascii 256),  ;; Name of the issuing organization (e.g., "Medical Board of X")
;;   website-hash: (string-ascii 256), ;; IPFS hash of issuer's official website/profile
;;   registration-date: uint    ;; Timestamp of registration
;; }
(define-map credential-issuers principal {
  name: (string-ascii 256),
  website-hash: (string-ascii 256),
  registration-date: uint
})

;; Map: medical-credentials
;; Stores metadata for each issued medical credential NFT.
;; Key: (credential-id uint)
;; Value: {
;;   issuer: principal,                  ;; Address of the entity that issued this credential
;;   holder: principal,                  ;; Address of the healthcare professional holding this credential
;;   title-hash: (string-ascii 256),     ;; IPFS hash of the credential title/type (e.g., "Medical License")
;;   description-hash: (string-ascii 256), ;; IPFS hash of detailed credential description/requirements
;;   issue-date: uint,                   ;; Timestamp of issuance
;;   expiration-date: uint,              ;; Timestamp of expiration (u0 if none)
;;   status: uint                        ;; Current status (ACTIVE, REVOKED, EXPIRED)
;; }
(define-map medical-credentials uint {
  issuer: principal,
  holder: principal,
  title-hash: (string-ascii 256),
  description-hash: (string-ascii 256),
  issue-date: uint,
  expiration-date: uint,
  status: uint
})

;; Map: credential-id-counter
;; Generates unique IDs for new medical credentials.
;; Value: (uint)
(define-private-variable credential-id-counter uint u0)

;; Map: current-treasury-balance
;; Stores the collected STX fees.
(define-private-variable current-treasury-balance uint u0)

;; --- Private Helper Functions ---

(define-private fun is-credential-issuer (address principal)
  (map-contains? credential-issuers address)
)

(define-private fun is-contract-owner ()
  (is-eq tx-sender ADMIN-ADDRESS)
)

;; --- Public Functions (Issuer and Admin) ---

;; @desc Registers a new credential issuer. Only the contract owner can register.
;; @param issuer-address principal - The address of the entity to register as an issuer.
;; @param name (string-ascii 256) - The official name of the issuing organization.
;; @param website-hash (string-ascii 256) - IPFS hash of the issuer's official website/profile.
;; @param current-timestamp uint - Current timestamp.
;; @returns (response bool uint) - OK true if registered, or an error.
(define-public fun register-issuer (
  issuer-address principal,
  name (string-ascii 256),
  website-hash (string-ascii 256),
  current-timestamp uint
))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq issuer-address (as-contract tx-sender))) ERR-ZERO-ADDRESS-NOT-ALLOWED)
    (asserts! (not (map-contains? credential-issuers issuer-address)) ERR-ISSUER-ALREADY-REGISTERED)
    (asserts! (not (is-eq name "")) ERR-INVALID-ISSUER)
    (asserts! (not (is-eq website-hash "")) ERR-INVALID-ISSUER)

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
(define-public fun remove-issuer (issuer-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (map-contains? credential-issuers issuer-address) ERR-ISSUER-NOT-REGISTERED)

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
(define-public fun issue-credential (
  holder-address principal,
  title-hash (string-ascii 256),
  description-hash (string-ascii 256),
  expiration-date uint,
  current-timestamp uint
))
  (begin
    (asserts! (is-credential-issuer tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq holder-address (as-contract tx-sender))) ERR-ZERO-ADDRESS-NOT-ALLOWED)
    (asserts! (not (is-eq title-hash "")) ERR-INVALID-TITLE_HASH)
    (asserts! (not (is-eq description-hash "")) ERR-INVALID-DESCRIPTION_HASH)
    (asserts! (>= (stx-get-balance tx-sender) ISSUANCE-FEE-STX) ERR-INSUFFICIENT-FUNDS)

    (var-set credential-id-counter (+ (var-get credential-id-counter) u1))
    (let ((new-credential-id (var-get credential-id-counter)))
      ;; Transfer issuance fee to treasury
      (try! (stx-transfer-from tx-sender ADMIN-ADDRESS ISSUANCE-FEE-STX))
      (var-set current-treasury-balance (+ (var-get current-treasury-balance) ISSUANCE-FEE-STX))

      ;; Mint the NFT
      (nft-mint medical-credential new-credential-id holder-address)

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
      (ok new-credential-id)
    )
  )
)

;; @desc Revokes an active medical credential. Only the original issuer can revoke.
;; @param credential-id uint - The ID of the credential to revoke.
;; @returns (response bool uint) - OK true if revoked, or an error.
(define-public fun revoke-credential (credential-id uint))
  (let
    ((credential-info (unwrap! (map-get? medical-credentials credential-id) ERR-CREDENTIAL-NOT-FOUND)))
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
(define-public fun withdraw-fees (amount uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (>= (var-get current-treasury-balance) amount) ERR-INSUFFICIENT-FUNDS)

    (var-set current-treasury-balance (- (var-get current-treasury-balance) amount))
    (try! (stx-transfer-to ADMIN-ADDRESS amount))
    (ok true)
  )
)

;; --- Public Functions (Holder) ---

;; @desc Transfers ownership of a medical credential NFT.
;; Note: This transfers the NFT, but the metadata still reflects the original holder/issuer.
;; Practical use cases might restrict this or require re-issuance.
;; For a DApp like MedVerify, transfer is often restricted to maintain integrity of who earned it.
;; A more robust system might require the holder to burn and issuer to re-issue,
;; or disallow direct transfer for "personal" credentials.
;; For competition purposes, NFT transfer function is included but its real-world
;; application here needs careful consideration.
;; @param credential-id uint - The ID of the credential to transfer.
;; @param sender principal - The current owner of the NFT.
;; @param recipient principal - The new owner of the NFT.
;; @returns (response bool uint) - OK true if transferred, or an error.
(define-public fun transfer (credential-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
    (nft-transfer? medical-credential credential-id sender recipient)
    ;; Note: The holder field in 'medical-credentials' map is NOT updated here.
    ;; This design choice emphasizes that the 'holder' in the metadata is who *earned* it,
    ;; not necessarily who *currently owns* the NFT if transfer is allowed.
    ;; For medical credentials, typically transfer of earned qualifications is not desired.
    ;; A more realistic approach might be to disallow transfer, or only allow burning.
    (ok true)
  )
)

;; --- Read-Only Functions ---

;; @desc Retrieves information about a registered issuer.
;; @param issuer-address principal - The address of the issuer.
;; @returns (response (tuple (name (string-ascii 256)) (website-hash (string-ascii 256)) (registration-date uint)) uint)
(define-read-only fun get-issuer-info (issuer-address principal)
  (ok (unwrap! (map-get? credential-issuers issuer-address) ERR-ISSUER-NOT-REGISTERED))
)

;; @desc Retrieves metadata for a specific medical credential.
;; @param credential-id uint - The ID of the credential.
;; @returns (response (tuple (issuer principal) (holder principal) (title-hash (string-ascii 256)) (description-hash (string-ascii 256)) (issue-date uint) (expiration-date uint) (status uint)) uint)
(define-read-only fun get-credential-metadata (credential-id uint)
  (ok (unwrap! (map-get? medical-credentials credential-id) ERR-CREDENTIAL-NOT-FOUND))
)

;; @desc Retrieves the owner of a medical credential NFT.
;; @param credential-id uint - The ID of the credential.
;; @returns (response (optional principal) uint) - OK with the owner address, or an error.
(define-read-only fun get-owner (credential-id uint)
  (ok (nft-get-owner? medical-credential credential-id))
)

;; @desc Checks if an address is a registered issuer.
;; @param address principal - The address to check.
;; @returns (response bool uint)
(define-read-only fun is-registered-issuer (address principal)
  (ok (is-credential-issuer address))
)

;; @desc Retrieves the current credential ID counter.
;; @returns (response uint uint)
(define-read-only fun get-credential-id-counter ())
  (ok (var-get credential-id-counter))
)

;; @desc Retrieves the current balance of the contract treasury.
;; @returns (response uint uint)
(define-read-only fun get-treasury-balance ())
  (ok (var-get current-treasury-balance))
)