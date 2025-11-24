;; title: geneKey
;; version: 1.0.0
;; summary: Token-gated access control for genetic data encryption keys
;; description: Manages private keys required to decrypt off-chain genetic data,
;;              securing ownership rights on the Stacks blockchain ledger.

;; traits
;;

;; token definitions
;; SIP-010 compliant fungible token for access control
(define-fungible-token gene-access-token)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-holder (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-data-not-found (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-amount (err u106))
(define-constant err-access-revoked (err u107))
(define-constant err-invalid-data-id (err u108))

;; Minimum tokens required for access
(define-constant min-token-balance u1000000) ;; 1 token (with 6 decimals)

;; data vars
;;
(define-data-var token-name (string-ascii 32) "GeneAccessToken")
(define-data-var token-symbol (string-ascii 10) "GENE")
(define-data-var token-decimals uint u6)
(define-data-var token-uri (optional (string-utf8 256)) none)

;; data maps
;;

;; Map to store encrypted genetic data references
;; Maps data-id to encrypted key reference (hash or IPFS CID)
(define-map genetic-data-registry
    { data-id: (string-ascii 64) }
    {
        owner: principal,
        encrypted-key-ref: (string-ascii 256),
        created-at: uint,
        access-level: uint,
        is-active: bool
    }
)

;; Map to track authorized accessors for each data-id
(define-map access-grants
    { data-id: (string-ascii 64), accessor: principal }
    {
        granted-at: uint,
        granted-by: principal,
        expires-at: (optional uint),
        is-revoked: bool
    }
)

;; Map to track token holders and their balance details
(define-map token-holder-details
    { holder: principal }
    {
        registered-at: uint,
        total-data-entries: uint,
        access-grants-given: uint
    }
)

;; Map for access audit trail
(define-map access-logs
    { data-id: (string-ascii 64), accessor: principal, timestamp: uint }
    { action: (string-ascii 32) }
)

;; public functions
;;

;; Mint tokens (only contract owner)
(define-public (mint (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> amount u0) err-invalid-amount)
        (try! (ft-mint? gene-access-token amount recipient))
        (update-holder-details recipient)
        (ok true)
    )
)

;; Transfer tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
    (begin
        (asserts! (is-eq tx-sender sender) err-unauthorized)
        (asserts! (>= (ft-get-balance gene-access-token sender) amount) err-insufficient-balance)
        (try! (ft-transfer? gene-access-token amount sender recipient))
        (update-holder-details recipient)
        (ok true)
    )
)

;; Register genetic data with encrypted key reference
(define-public (register-genetic-data
    (data-id (string-ascii 64))
    (encrypted-key-ref (string-ascii 256))
    (access-level uint))
    (let
        (
            (caller tx-sender)
            (caller-balance (ft-get-balance gene-access-token caller))
        )
        ;; Verify caller has minimum token balance
        (asserts! (>= caller-balance min-token-balance) err-not-token-holder)
        ;; Verify data-id doesn't already exist
        (asserts! (is-none (map-get? genetic-data-registry { data-id: data-id })) err-already-exists)

        ;; Register the data
        (map-set genetic-data-registry
            { data-id: data-id }
            {
                owner: caller,
                encrypted-key-ref: encrypted-key-ref,
                created-at: stacks-block-height,
                access-level: access-level,
                is-active: true
            }
        )

        ;; Update holder statistics
        (match (map-get? token-holder-details { holder: caller })
            holder-info (map-set token-holder-details
                { holder: caller }
                (merge holder-info { total-data-entries: (+ (get total-data-entries holder-info) u1) })
            )
            (map-set token-holder-details
                { holder: caller }
                {
                    registered-at: stacks-block-height,
                    total-data-entries: u1,
                    access-grants-given: u0
                }
            )
        )

        (ok data-id)
    )
)

;; Grant access to another principal
(define-public (grant-access
    (data-id (string-ascii 64))
    (accessor principal)
    (expires-at (optional uint)))
    (let
        (
            (data-info (unwrap! (map-get? genetic-data-registry { data-id: data-id }) err-data-not-found))
            (accessor-balance (ft-get-balance gene-access-token accessor))
        )
        ;; Verify caller is the data owner
        (asserts! (is-eq tx-sender (get owner data-info)) err-unauthorized)
        ;; Verify data is active
        (asserts! (get is-active data-info) err-invalid-data-id)
        ;; Verify accessor has minimum token balance
        (asserts! (>= accessor-balance min-token-balance) err-not-token-holder)

        ;; Grant access
        (map-set access-grants
            { data-id: data-id, accessor: accessor }
            {
                granted-at: stacks-block-height,
                granted-by: tx-sender,
                expires-at: expires-at,
                is-revoked: false
            }
        )

        ;; Update granter statistics
        (match (map-get? token-holder-details { holder: tx-sender })
            holder-info (map-set token-holder-details
                { holder: tx-sender }
                (merge holder-info { access-grants-given: (+ (get access-grants-given holder-info) u1) })
            )
            true
        )

        (ok true)
    )
)

;; Revoke access from a principal
(define-public (revoke-access
    (data-id (string-ascii 64))
    (accessor principal))
    (let
        (
            (data-info (unwrap! (map-get? genetic-data-registry { data-id: data-id }) err-data-not-found))
            (access-info (unwrap! (map-get? access-grants { data-id: data-id, accessor: accessor }) err-data-not-found))
        )
        ;; Verify caller is the data owner
        (asserts! (is-eq tx-sender (get owner data-info)) err-unauthorized)

        ;; Revoke access
        (map-set access-grants
            { data-id: data-id, accessor: accessor }
            (merge access-info { is-revoked: true })
        )

        (ok true)
    )
)

;; Deactivate genetic data entry (soft delete)
(define-public (deactivate-data (data-id (string-ascii 64)))
    (let
        (
            (data-info (unwrap! (map-get? genetic-data-registry { data-id: data-id }) err-data-not-found))
        )
        ;; Verify caller is the data owner
        (asserts! (is-eq tx-sender (get owner data-info)) err-unauthorized)

        ;; Deactivate
        (map-set genetic-data-registry
            { data-id: data-id }
            (merge data-info { is-active: false })
        )

        (ok true)
    )
)

;; Update encrypted key reference (for key rotation)
(define-public (update-encrypted-key-ref
    (data-id (string-ascii 64))
    (new-encrypted-key-ref (string-ascii 256)))
    (let
        (
            (data-info (unwrap! (map-get? genetic-data-registry { data-id: data-id }) err-data-not-found))
        )
        ;; Verify caller is the data owner
        (asserts! (is-eq tx-sender (get owner data-info)) err-unauthorized)
        ;; Verify data is active
        (asserts! (get is-active data-info) err-invalid-data-id)

        ;; Update key reference
        (map-set genetic-data-registry
            { data-id: data-id }
            (merge data-info { encrypted-key-ref: new-encrypted-key-ref })
        )

        (ok true)
    )
)

;; read only functions
;;

;; Get token information
(define-read-only (get-name)
    (ok (var-get token-name))
)

(define-read-only (get-symbol)
    (ok (var-get token-symbol))
)

(define-read-only (get-decimals)
    (ok (var-get token-decimals))
)

(define-read-only (get-balance (account principal))
    (ok (ft-get-balance gene-access-token account))
)

(define-read-only (get-total-supply)
    (ok (ft-get-supply gene-access-token))
)

(define-read-only (get-token-uri)
    (ok (var-get token-uri))
)

;; Check if a principal has minimum required tokens
(define-read-only (has-access-tokens (account principal))
    (>= (ft-get-balance gene-access-token account) min-token-balance)
)

;; Get genetic data information
(define-read-only (get-genetic-data (data-id (string-ascii 64)))
    (ok (map-get? genetic-data-registry { data-id: data-id }))
)

;; Check if a principal has access to specific data
(define-read-only (check-access (data-id (string-ascii 64)) (accessor principal))
    (let
        (
            (data-info (map-get? genetic-data-registry { data-id: data-id }))
            (access-grant (map-get? access-grants { data-id: data-id, accessor: accessor }))
        )
        (match data-info
            data
                (if (is-eq accessor (get owner data))
                    ;; Owner always has access if data is active
                    (ok (get is-active data))
                    ;; Check access grant for non-owners
                    (match access-grant
                        grant
                            (ok (and
                                (get is-active data)
                                (not (get is-revoked grant))
                                (match (get expires-at grant)
                                    expiry (<= stacks-block-height expiry)
                                    true
                                )
                                (>= (ft-get-balance gene-access-token accessor) min-token-balance)
                            ))
                        (ok false)
                    )
                )
            (ok false)
        )
    )
)

;; Get access grant details
(define-read-only (get-access-grant (data-id (string-ascii 64)) (accessor principal))
    (ok (map-get? access-grants { data-id: data-id, accessor: accessor }))
)

;; Get token holder details
(define-read-only (get-holder-details (holder principal))
    (ok (map-get? token-holder-details { holder: holder }))
)

;; Get encrypted key reference if authorized
(define-read-only (get-encrypted-key-ref (data-id (string-ascii 64)) (accessor principal))
    (let
        (
            (has-access (unwrap! (check-access data-id accessor) err-unauthorized))
            (data-info (unwrap! (map-get? genetic-data-registry { data-id: data-id }) err-data-not-found))
        )
        (asserts! has-access err-unauthorized)
        (ok (get encrypted-key-ref data-info))
    )
)

;; Get minimum token balance requirement
(define-read-only (get-min-token-balance)
    (ok min-token-balance)
)

;; Check if principal is contract owner
(define-read-only (is-contract-owner (account principal))
    (ok (is-eq account contract-owner))
)

;; private functions
;;

;; Update or create holder details
(define-private (update-holder-details (holder principal))
    (match (map-get? token-holder-details { holder: holder })
        existing true
        (begin
            (map-set token-holder-details
                { holder: holder }
                {
                    registered-at: stacks-block-height,
                    total-data-entries: u0,
                    access-grants-given: u0
                }
            )
            true
        )
    )
)
