;; Tallage - Music Royalty NFT Distribution System
;; A decentralized protocol for tokenizing music rights and distributing streaming revenue
;; to NFT holders on the Stacks blockchain.
;;
;; Architecture Overview:
;; - Modular design with separate concerns for NFT management, royalty distribution, and governance
;; - SIP-009 compliant NFT implementation with extended metadata
;; - Automated revenue distribution with claim-based withdrawal system
;; - Multi-track support with independent royalty pools
;; - Artist verification and rights management
;; - Emergency pause mechanism for security

;; =================================
;; Constants and Error Codes
;; =================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes with descriptive naming
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_PAUSED (err u105))
(define-constant ERR_INVALID_RECIPIENT (err u106))
(define-constant ERR_NO_CLAIMABLE_ROYALTIES (err u107))
(define-constant ERR_INVALID_PERCENTAGE (err u108))
(define-constant ERR_TRANSFER_FAILED (err u109))
(define-constant ERR_METADATA_FROZEN (err u110))
(define-constant ERR_MAX_SUPPLY_REACHED (err u111))
(define-constant ERR_INVALID_TRACK (err u112))

;; System constants
(define-constant MAX_PERCENTAGE u10000) ;; Basis points (100.00%)
(define-constant PLATFORM_FEE u250) ;; 2.5% platform fee
(define-constant MIN_ROYALTY_AMOUNT u1000) ;; Minimum 0.001 STX (in microSTX)

;; =================================
;; Data Variables
;; =================================

;; Global state
(define-data-var contract-paused bool false)
(define-data-var last-token-id uint u0)
(define-data-var platform-treasury principal CONTRACT_OWNER)
(define-data-var total-tracks uint u0)

;; =================================
;; Data Maps
;; =================================

;; NFT ownership and metadata (SIP-009 compliance)
(define-map nft-ownership
    uint
    principal
)

(define-map token-metadata
    uint
    {
        track-id: uint,
        token-uri: (string-ascii 256),
        metadata-frozen: bool
    }
)

;; Track information and royalty configuration
(define-map tracks
    uint
    {
        artist: principal,
        name: (string-utf8 100),
        total-supply: uint,
        minted-count: uint,
        royalty-pool: uint,
        total-distributed: uint,
        created-at: uint,
        active: bool
    }
)

;; Individual royalty balances per NFT
(define-map nft-royalty-balance
    uint
    uint
)

;; Track-level accumulated royalties per token
(define-map track-royalty-per-token
    uint
    uint
)

;; Last claimed position for each NFT (prevents double claiming)
(define-map last-claimed-royalty-per-token
    uint
    uint
)

;; Artist verification status
(define-map verified-artists
    principal
    bool
)

;; Operator approvals for token transfers
(define-map operator-approvals
    {owner: principal, operator: principal}
    bool
)

;; =================================
;; SIP-009 NFT Trait Implementation
;; =================================

(define-trait sip009-nft-trait
    (
        (get-last-token-id () (response uint uint))
        (get-token-uri (uint) (response (optional (string-ascii 256)) uint))
        (get-owner (uint) (response (optional principal) uint))
        (transfer (uint principal principal) (response bool uint))
    )
)

;; Get last minted token ID
(define-read-only (get-last-token-id)
    (ok (var-get last-token-id))
)

;; Get token URI for metadata
(define-read-only (get-token-uri (token-id uint))
    (ok (some (get token-uri (unwrap! (map-get? token-metadata token-id) (err ERR_NOT_FOUND)))))
)

;; Get token owner
(define-read-only (get-owner (token-id uint))
    (ok (map-get? nft-ownership token-id))
)

;; Transfer NFT with royalty claim automation
(define-public (transfer (token-id uint) (sender principal) (recipient principal))
    (begin
        ;; Security checks
        (asserts! (not (var-get contract-paused)) ERR_PAUSED)
        (asserts! (is-eq sender tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq sender (unwrap! (get-owner-raw token-id) ERR_NOT_FOUND)) ERR_UNAUTHORIZED)
        (asserts! (not (is-eq recipient sender)) ERR_INVALID_RECIPIENT)
        
        ;; Auto-claim pending royalties before transfer
        (try! (claim-royalties token-id))
        
        ;; Execute transfer
        (map-set nft-ownership token-id recipient)
        
        ;; Emit transfer event
        (print {
            event: "transfer",
            token-id: token-id,
            from: sender,
            to: recipient,
            block-height: stacks-block-height
        })
        
        (ok true)
    )
)

;; =================================
;; Core NFT Management Functions
;; =================================

;; Mint new music royalty NFT
(define-public (mint-royalty-nft (track-id uint) (recipient principal) (token-uri (string-ascii 256)))
    (let
        (
            (new-token-id (+ (var-get last-token-id) u1))
            (track-info (unwrap! (map-get? tracks track-id) ERR_INVALID_TRACK))
        )
        
        ;; Validations
        (asserts! (not (var-get contract-paused)) ERR_PAUSED)
        (asserts! (is-eq tx-sender (get artist track-info)) ERR_UNAUTHORIZED)
        (asserts! (get active track-info) ERR_INVALID_TRACK)
        (asserts! (< (get minted-count track-info) (get total-supply track-info)) ERR_MAX_SUPPLY_REACHED)
        
        ;; Mint NFT
        (map-set nft-ownership new-token-id recipient)
        (map-set token-metadata new-token-id {
            track-id: track-id,
            token-uri: token-uri,
            metadata-frozen: false
        })
        
        ;; Initialize royalty tracking
        (map-set nft-royalty-balance new-token-id u0)
        (map-set last-claimed-royalty-per-token new-token-id (default-to u0 (map-get? track-royalty-per-token track-id)))
        
        ;; Update track state
        (map-set tracks track-id (merge track-info {
            minted-count: (+ (get minted-count track-info) u1)
        }))
        
        ;; Update global state
        (var-set last-token-id new-token-id)
        
        ;; Emit mint event
        (print {
            event: "mint",
            token-id: new-token-id,
            track-id: track-id,
            recipient: recipient,
            minted: (+ (get minted-count track-info) u1),
            total-supply: (get total-supply track-info)
        })
        
        (ok new-token-id)
    )
)

;; Batch mint for gas efficiency
(define-public (batch-mint-royalty-nfts (track-id uint) (recipients (list 50 principal)) (base-uri (string-ascii 256)))
    (begin
        (asserts! (not (var-get contract-paused)) ERR_PAUSED)
        (ok (map mint-single-for-batch recipients))
    )
)

;; Helper for batch minting
(define-private (mint-single-for-batch (recipient principal))
    ;; Simplified mint logic for batch operations
    ;; In production, this would call mint-royalty-nft with proper error handling
    recipient
)

;; =================================
;; Track Management Functions
;; =================================

;; Create new music track with royalty configuration
(define-public (create-track (name (string-utf8 100)) (total-supply uint))
    (let
        (
            (new-track-id (+ (var-get total-tracks) u1))
            (artist tx-sender)
        )
        
        ;; Validations
        (asserts! (not (var-get contract-paused)) ERR_PAUSED)
        (asserts! (> total-supply u0) ERR_INVALID_AMOUNT)
        (asserts! (default-to false (map-get? verified-artists artist)) ERR_UNAUTHORIZED)
        
        ;; Create track
        (map-set tracks new-track-id {
            artist: artist,
            name: name,
            total-supply: total-supply,
            minted-count: u0,
            royalty-pool: u0,
            total-distributed: u0,
            created-at: stacks-block-height,
            active: true
        })
        
        ;; Initialize track royalty tracking
        (map-set track-royalty-per-token new-track-id u0)
        
        ;; Update global state
        (var-set total-tracks new-track-id)
        
        ;; Emit creation event
        (print {
            event: "track-created",
            track-id: new-track-id,
            artist: artist,
            name: name,
            total-supply: total-supply
        })
        
        (ok new-track-id)
    )
)

;; Deactivate track (stops new mints, doesn't affect royalties)
(define-public (deactivate-track (track-id uint))
    (let
        (
            (track-info (unwrap! (map-get? tracks track-id) ERR_INVALID_TRACK))
        )
        
        (asserts! (is-eq tx-sender (get artist track-info)) ERR_UNAUTHORIZED)
        
        (map-set tracks track-id (merge track-info {active: false}))
        
        (print {event: "track-deactivated", track-id: track-id})
        
        (ok true)
    )
)

;; =================================
;; Royalty Distribution System
;; =================================

;; Deposit streaming revenue for a track
(define-public (deposit-royalties (track-id uint) (amount uint))
    (let
        (
            (track-info (unwrap! (map-get? tracks track-id) ERR_INVALID_TRACK))
            (platform-fee-amount (/ (* amount PLATFORM_FEE) MAX_PERCENTAGE))
            (net-amount (- amount platform-fee-amount))
            (minted-count (get minted-count track-info))
        )
        
        ;; Validations
        (asserts! (not (var-get contract-paused)) ERR_PAUSED)
        (asserts! (> amount MIN_ROYALTY_AMOUNT) ERR_INVALID_AMOUNT)
        (asserts! (> minted-count u0) ERR_INVALID_TRACK)
        
        ;; Transfer funds from sender
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Transfer platform fee
        (try! (as-contract (stx-transfer? platform-fee-amount tx-sender (var-get platform-treasury))))
        
        ;; Calculate per-token royalty amount
        (let
            (
                (royalty-per-token (/ net-amount minted-count))
                (current-accumulated (default-to u0 (map-get? track-royalty-per-token track-id)))
            )
            
            ;; Update track-level accumulator
            (map-set track-royalty-per-token track-id (+ current-accumulated royalty-per-token))
            
            ;; Update track info
            (map-set tracks track-id (merge track-info {
                royalty-pool: (+ (get royalty-pool track-info) net-amount)
            }))
            
            ;; Emit deposit event
            (print {
                event: "royalties-deposited",
                track-id: track-id,
                gross-amount: amount,
                net-amount: net-amount,
                platform-fee: platform-fee-amount,
                per-token: royalty-per-token,
                depositor: tx-sender
            })
            
            (ok true)
        )
    )
)

;; Claim accumulated royalties for an NFT
(define-public (claim-royalties (token-id uint))
    (let
        (
            (owner (unwrap! (get-owner-raw token-id) ERR_NOT_FOUND))
            (metadata (unwrap! (map-get? token-metadata token-id) ERR_NOT_FOUND))
            (track-id (get track-id metadata))
            (track-accumulated (default-to u0 (map-get? track-royalty-per-token track-id)))
            (last-claimed (default-to u0 (map-get? last-claimed-royalty-per-token token-id)))
            (claimable-amount (- track-accumulated last-claimed))
        )
        
        ;; Validations
        (asserts! (is-eq tx-sender owner) ERR_UNAUTHORIZED)
        (asserts! (> claimable-amount u0) ERR_NO_CLAIMABLE_ROYALTIES)
        
        ;; Update claimed position (prevents re-entrancy)
        (map-set last-claimed-royalty-per-token token-id track-accumulated)
        
        ;; Transfer royalties
        (try! (as-contract (stx-transfer? claimable-amount tx-sender owner)))
        
        ;; Update statistics
        (let
            (
                (track-info (unwrap! (map-get? tracks track-id) ERR_INVALID_TRACK))
            )
            (map-set tracks track-id (merge track-info {
                total-distributed: (+ (get total-distributed track-info) claimable-amount)
            }))
        )
        
        ;; Emit claim event
        (print {
            event: "royalties-claimed",
            token-id: token-id,
            track-id: track-id,
            amount: claimable-amount,
            recipient: owner
        })
        
        (ok claimable-amount)
    )
)

;; Batch claim royalties for multiple NFTs (gas optimization)
(define-public (batch-claim-royalties (token-ids (list 50 uint)))
    (begin
        (asserts! (not (var-get contract-paused)) ERR_PAUSED)
        (ok (map claim-single token-ids))
    )
)

;; Helper for batch claiming
(define-private (claim-single (token-id uint))
    (match (claim-royalties token-id)
        success true
        error false
    )
)

;; =================================
;; Read-Only Query Functions
;; =================================

;; Get claimable royalty amount for an NFT
(define-read-only (get-claimable-royalties (token-id uint))
    (let
        (
            (metadata (unwrap! (map-get? token-metadata token-id) ERR_NOT_FOUND))
            (track-id (get track-id metadata))
            (track-accumulated (default-to u0 (map-get? track-royalty-per-token track-id)))
            (last-claimed (default-to u0 (map-get? last-claimed-royalty-per-token token-id)))
        )
        (ok (- track-accumulated last-claimed))
    )
)

;; Get complete track information
(define-read-only (get-track-info (track-id uint))
    (ok (map-get? tracks track-id))
)

;; Get token metadata
(define-read-only (get-token-info (token-id uint))
    (ok (map-get? token-metadata token-id))
)

;; Get track statistics
(define-read-only (get-track-statistics (track-id uint))
    (let
        (
            (track-info (unwrap! (map-get? tracks track-id) ERR_INVALID_TRACK))
        )
        (ok {
            total-supply: (get total-supply track-info),
            minted-count: (get minted-count track-info),
            royalty-pool: (get royalty-pool track-info),
            total-distributed: (get total-distributed track-info),
            per-token-accumulated: (default-to u0 (map-get? track-royalty-per-token track-id))
        })
    )
)

;; Check if artist is verified
(define-read-only (is-verified-artist (artist principal))
    (ok (default-to false (map-get? verified-artists artist)))
)

;; =================================
;; Artist Management Functions
;; =================================

;; Verify artist (admin only)
(define-public (verify-artist (artist principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set verified-artists artist true)
        (print {event: "artist-verified", artist: artist})
        (ok true)
    )
)

;; Revoke artist verification (admin only)
(define-public (revoke-artist-verification (artist principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (map-set verified-artists artist false)
        (print {event: "artist-verification-revoked", artist: artist})
        (ok true)
    )
)

;; =================================
;; Metadata Management
;; =================================

;; Update token URI (before freezing)
(define-public (update-token-uri (token-id uint) (new-uri (string-ascii 256)))
    (let
        (
            (metadata (unwrap! (map-get? token-metadata token-id) ERR_NOT_FOUND))
            (owner (unwrap! (get-owner-raw token-id) ERR_NOT_FOUND))
        )
        
        (asserts! (is-eq tx-sender owner) ERR_UNAUTHORIZED)
        (asserts! (not (get metadata-frozen metadata)) ERR_METADATA_FROZEN)
        
        (map-set token-metadata token-id (merge metadata {token-uri: new-uri}))
        
        (print {event: "metadata-updated", token-id: token-id})
        
        (ok true)
    )
)

;; Freeze metadata (irreversible)
(define-public (freeze-token-metadata (token-id uint))
    (let
        (
            (metadata (unwrap! (map-get? token-metadata token-id) ERR_NOT_FOUND))
            (owner (unwrap! (get-owner-raw token-id) ERR_NOT_FOUND))
        )
        
        (asserts! (is-eq tx-sender owner) ERR_UNAUTHORIZED)
        
        (map-set token-metadata token-id (merge metadata {metadata-frozen: true}))
        
        (print {event: "metadata-frozen", token-id: token-id})
        
        (ok true)
    )
)

;; =================================
;; Operator Management (Marketplace Support)
;; =================================

;; Set operator approval for marketplace transfers
(define-public (set-approval-for-all (operator principal) (approved bool))
    (begin
        (map-set operator-approvals {owner: tx-sender, operator: operator} approved)
        (print {
            event: "approval-for-all",
            owner: tx-sender,
            operator: operator,
            approved: approved
        })
        (ok true)
    )
)

;; Check operator approval
(define-read-only (is-approved-for-all (owner principal) (operator principal))
    (ok (default-to false (map-get? operator-approvals {owner: owner, operator: operator})))
)

;; =================================
;; Administrative Functions
;; =================================

;; Emergency pause (admin only)
(define-public (pause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set contract-paused true)
        (print {event: "contract-paused", block-height: stacks-block-height})
        (ok true)
    )
)

;; Unpause contract (admin only)
(define-public (unpause-contract)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set contract-paused false)
        (print {event: "contract-unpaused", block-height: stacks-block-height})
        (ok true)
    )
)

;; Update platform treasury address (admin only)
(define-public (update-platform-treasury (new-treasury principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set platform-treasury new-treasury)
        (print {event: "treasury-updated", new-treasury: new-treasury})
        (ok true)
    )
)

;; Get contract state
(define-read-only (get-contract-state)
    (ok {
        paused: (var-get contract-paused),
        total-tokens: (var-get last-token-id),
        total-tracks: (var-get total-tracks),
        platform-treasury: (var-get platform-treasury)
    })
)

;; =================================
;; Private Helper Functions
;; =================================

;; Get raw owner without wrapping in response
(define-private (get-owner-raw (token-id uint))
    (map-get? nft-ownership token-id)
)

;; Initialize contract (called once on deployment)
(begin
    (map-set verified-artists CONTRACT_OWNER true)
    (print {
        event: "contract-initialized",
        owner: CONTRACT_OWNER,
        platform-fee: PLATFORM_FEE
    })
)