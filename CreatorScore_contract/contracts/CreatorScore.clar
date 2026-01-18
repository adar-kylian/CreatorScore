;; title: CreatorScore
;; version: 1.0.0
;; summary: NFT Creator Reputation and Quality Verification System
;; description: Tracks NFT creator authenticity, royalty compliance, and collection
;;              performance with metadata oracles for quality verification.

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CREATOR-NOT-FOUND (err u101))
(define-constant ERR-COLLECTION-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-REGISTERED (err u103))
(define-constant ERR-INVALID-SCORE (err u104))
(define-constant ERR-NOT-ORACLE (err u105))
(define-constant ERR-INVALID-VERIFICATION (err u106))
(define-constant ERR-COLLECTION-EXISTS (err u107))
(define-constant ERR-INVALID-ROYALTY (err u108))
(define-constant ERR-SELF-VERIFICATION (err u109))

;; Score boundaries
(define-constant MAX-SCORE u100)
(define-constant MIN-SCORE u0)
(define-constant INITIAL-SCORE u50)

;; Royalty boundaries (in basis points, 10000 = 100%)
(define-constant MAX-ROYALTY-BPS u2500) ;; 25% max royalty
(define-constant ROYALTY-DENOMINATOR u10000)

;; Verification status codes
(define-constant VERIFICATION-PENDING u0)
(define-constant VERIFICATION-APPROVED u1)
(define-constant VERIFICATION-REJECTED u2)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Total registered creators
(define-data-var total-creators uint u0)

;; Total collections
(define-data-var total-collections uint u0)

;; Total verifications performed
(define-data-var total-verifications uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Creator profile with reputation data
(define-map creators
  { creator: principal }
  {
    authenticity-score: uint,
    royalty-compliance-score: uint,
    performance-score: uint,
    overall-score: uint,
    total-collections: uint,
    total-sales: uint,
    verification-status: uint,
    registered-at: uint,
    last-updated: uint
  }
)

;; Oracle registry for metadata verification
(define-map oracles
  { oracle: principal }
  {
    is-active: bool,
    verifications-count: uint,
    added-at: uint
  }
)

;; Collection data linked to creators
(define-map collections
  { collection-id: uint }
  {
    creator: principal,
    name: (string-ascii 64),
    royalty-bps: uint,
    total-items: uint,
    verified-items: uint,
    floor-price: uint,
    total-volume: uint,
    is-verified: bool,
    created-at: uint
  }
)

;; Creator to collection mapping for lookup
(define-map creator-collections
  { creator: principal, index: uint }
  { collection-id: uint }
)

;; Verification records from oracles
(define-map verifications
  { verification-id: uint }
  {
    oracle: principal,
    creator: principal,
    collection-id: uint,
    verification-type: (string-ascii 32),
    result: bool,
    metadata-hash: (buff 32),
    timestamp: uint
  }
)

;; Royalty payment tracking per collection
(define-map royalty-payments
  { collection-id: uint }
  {
    expected-payments: uint,
    actual-payments: uint,
    compliance-rate: uint
  }
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Calculate overall score from component scores
(define-private (calculate-overall-score (authenticity uint) (royalty-compliance uint) (performance uint))
  (/ (+ (+ (* authenticity u40) (* royalty-compliance u35)) (* performance u25)) u100)
)

;; Validate score is within bounds
(define-private (is-valid-score (score uint))
  (and (>= score MIN-SCORE) (<= score MAX-SCORE))
)

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is an active oracle
(define-private (is-active-oracle (caller principal))
  (match (map-get? oracles { oracle: caller })
    oracle-data (get is-active oracle-data)
    false
  )
)

;; Update creator's last-updated timestamp
(define-private (update-timestamp (creator principal))
  (match (map-get? creators { creator: creator })
    creator-data (map-set creators
      { creator: creator }
      (merge creator-data { last-updated: stacks-block-height })
    )
    false
  )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Register a new creator
(define-public (register-creator)
  (let
    (
      (caller tx-sender)
      (current-total (var-get total-creators))
    )
    ;; Check if creator is already registered
    (asserts! (is-none (map-get? creators { creator: caller })) ERR-ALREADY-REGISTERED)

    ;; Create creator profile
    (map-set creators
      { creator: caller }
      {
        authenticity-score: INITIAL-SCORE,
        royalty-compliance-score: INITIAL-SCORE,
        performance-score: INITIAL-SCORE,
        overall-score: INITIAL-SCORE,
        total-collections: u0,
        total-sales: u0,
        verification-status: VERIFICATION-PENDING,
        registered-at: stacks-block-height,
        last-updated: stacks-block-height
      }
    )

    ;; Increment total creators
    (var-set total-creators (+ current-total u1))

    (ok true)
  )
)

;; Create a new collection
(define-public (create-collection (name (string-ascii 64)) (royalty-bps uint) (total-items uint))
  (let
    (
      (caller tx-sender)
      (collection-id (+ (var-get total-collections) u1))
      (creator-data (unwrap! (map-get? creators { creator: caller }) ERR-CREATOR-NOT-FOUND))
      (creator-collection-count (get total-collections creator-data))
    )
    ;; Validate royalty rate
    (asserts! (<= royalty-bps MAX-ROYALTY-BPS) ERR-INVALID-ROYALTY)

    ;; Create collection
    (map-set collections
      { collection-id: collection-id }
      {
        creator: caller,
        name: name,
        royalty-bps: royalty-bps,
        total-items: total-items,
        verified-items: u0,
        floor-price: u0,
        total-volume: u0,
        is-verified: false,
        created-at: stacks-block-height
      }
    )

    ;; Link collection to creator
    (map-set creator-collections
      { creator: caller, index: creator-collection-count }
      { collection-id: collection-id }
    )

    ;; Initialize royalty tracking
    (map-set royalty-payments
      { collection-id: collection-id }
      {
        expected-payments: u0,
        actual-payments: u0,
        compliance-rate: u100
      }
    )

    ;; Update creator's collection count
    (map-set creators
      { creator: caller }
      (merge creator-data {
        total-collections: (+ creator-collection-count u1),
        last-updated: stacks-block-height
      })
    )

    ;; Increment total collections
    (var-set total-collections collection-id)

    (ok collection-id)
  )
)

;; Add oracle (contract owner only)
(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? oracles { oracle: oracle })) ERR-ALREADY-REGISTERED)

    (map-set oracles
      { oracle: oracle }
      {
        is-active: true,
        verifications-count: u0,
        added-at: stacks-block-height
      }
    )

    (ok true)
  )
)

;; Remove oracle (contract owner only)
(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

    (match (map-get? oracles { oracle: oracle })
      oracle-data (begin
        (map-set oracles
          { oracle: oracle }
          (merge oracle-data { is-active: false })
        )
        (ok true)
      )
      ERR-NOT-ORACLE
    )
  )
)

;; Submit verification (oracle only)
(define-public (submit-verification
    (creator principal)
    (collection-id uint)
    (verification-type (string-ascii 32))
    (result bool)
    (metadata-hash (buff 32)))
  (let
    (
      (caller tx-sender)
      (verification-id (+ (var-get total-verifications) u1))
      (oracle-data (unwrap! (map-get? oracles { oracle: caller }) ERR-NOT-ORACLE))
      (creator-data (unwrap! (map-get? creators { creator: creator }) ERR-CREATOR-NOT-FOUND))
      (collection-data (unwrap! (map-get? collections { collection-id: collection-id }) ERR-COLLECTION-NOT-FOUND))
    )
    ;; Verify oracle is active
    (asserts! (get is-active oracle-data) ERR-NOT-ORACLE)

    ;; Verify collection belongs to creator
    (asserts! (is-eq (get creator collection-data) creator) ERR-NOT-AUTHORIZED)

    ;; Prevent self-verification
    (asserts! (not (is-eq caller creator)) ERR-SELF-VERIFICATION)

    ;; Store verification record
    (map-set verifications
      { verification-id: verification-id }
      {
        oracle: caller,
        creator: creator,
        collection-id: collection-id,
        verification-type: verification-type,
        result: result,
        metadata-hash: metadata-hash,
        timestamp: stacks-block-height
      }
    )

    ;; Update oracle verification count
    (map-set oracles
      { oracle: caller }
      (merge oracle-data { verifications-count: (+ (get verifications-count oracle-data) u1) })
    )

    ;; Update collection verification status if successful
    (if result
      (map-set collections
        { collection-id: collection-id }
        (merge collection-data {
          is-verified: true,
          verified-items: (+ (get verified-items collection-data) u1)
        })
      )
      true
    )

    ;; Update creator verification status
    (if result
      (map-set creators
        { creator: creator }
        (merge creator-data {
          verification-status: VERIFICATION-APPROVED,
          last-updated: stacks-block-height
        })
      )
      true
    )

    ;; Increment total verifications
    (var-set total-verifications verification-id)

    (ok verification-id)
  )
)

;; Update authenticity score (oracle only)
(define-public (update-authenticity-score (creator principal) (new-score uint))
  (let
    (
      (caller tx-sender)
      (creator-data (unwrap! (map-get? creators { creator: creator }) ERR-CREATOR-NOT-FOUND))
    )
    ;; Verify caller is active oracle
    (asserts! (is-active-oracle caller) ERR-NOT-ORACLE)

    ;; Validate score
    (asserts! (is-valid-score new-score) ERR-INVALID-SCORE)

    ;; Update score
    (let
      (
        (royalty-score (get royalty-compliance-score creator-data))
        (performance-score (get performance-score creator-data))
        (new-overall (calculate-overall-score new-score royalty-score performance-score))
      )
      (map-set creators
        { creator: creator }
        (merge creator-data {
          authenticity-score: new-score,
          overall-score: new-overall,
          last-updated: stacks-block-height
        })
      )
    )

    (ok true)
  )
)

;; Record royalty payment
(define-public (record-royalty-payment (collection-id uint) (expected uint) (actual uint))
  (let
    (
      (caller tx-sender)
      (collection-data (unwrap! (map-get? collections { collection-id: collection-id }) ERR-COLLECTION-NOT-FOUND))
      (creator (get creator collection-data))
      (payment-data (unwrap! (map-get? royalty-payments { collection-id: collection-id }) ERR-COLLECTION-NOT-FOUND))
      (creator-data (unwrap! (map-get? creators { creator: creator }) ERR-CREATOR-NOT-FOUND))
    )
    ;; Only oracle or contract owner can record payments
    (asserts! (or (is-active-oracle caller) (is-contract-owner)) ERR-NOT-AUTHORIZED)

    ;; Update payment tracking
    (let
      (
        (new-expected (+ (get expected-payments payment-data) expected))
        (new-actual (+ (get actual-payments payment-data) actual))
        (new-compliance-rate (if (> new-expected u0)
                              (/ (* new-actual u100) new-expected)
                              u100))
        (new-royalty-score (if (> new-compliance-rate u100) u100 new-compliance-rate))
        (authenticity-score (get authenticity-score creator-data))
        (performance-score (get performance-score creator-data))
        (new-overall (calculate-overall-score authenticity-score new-royalty-score performance-score))
      )
      ;; Update royalty payments
      (map-set royalty-payments
        { collection-id: collection-id }
        {
          expected-payments: new-expected,
          actual-payments: new-actual,
          compliance-rate: new-compliance-rate
        }
      )

      ;; Update creator's royalty compliance score
      (map-set creators
        { creator: creator }
        (merge creator-data {
          royalty-compliance-score: new-royalty-score,
          overall-score: new-overall,
          last-updated: stacks-block-height
        })
      )
    )

    (ok true)
  )
)

;; Record sale and update performance
(define-public (record-sale (collection-id uint) (sale-price uint))
  (let
    (
      (caller tx-sender)
      (collection-data (unwrap! (map-get? collections { collection-id: collection-id }) ERR-COLLECTION-NOT-FOUND))
      (creator (get creator collection-data))
      (creator-data (unwrap! (map-get? creators { creator: creator }) ERR-CREATOR-NOT-FOUND))
    )
    ;; Only oracle or contract owner can record sales
    (asserts! (or (is-active-oracle caller) (is-contract-owner)) ERR-NOT-AUTHORIZED)

    ;; Update collection stats
    (map-set collections
      { collection-id: collection-id }
      (merge collection-data {
        total-volume: (+ (get total-volume collection-data) sale-price),
        floor-price: (if (or (is-eq (get floor-price collection-data) u0)
                            (< sale-price (get floor-price collection-data)))
                        sale-price
                        (get floor-price collection-data))
      })
    )

    ;; Update creator sales count
    (let
      (
        (new-sales (+ (get total-sales creator-data) u1))
        ;; Performance score increases with sales (capped at 100)
        (new-performance (if (> (+ (get performance-score creator-data) u1) MAX-SCORE)
                           MAX-SCORE
                           (+ (get performance-score creator-data) u1)))
        (authenticity-score (get authenticity-score creator-data))
        (royalty-score (get royalty-compliance-score creator-data))
        (new-overall (calculate-overall-score authenticity-score royalty-score new-performance))
      )
      (map-set creators
        { creator: creator }
        (merge creator-data {
          total-sales: new-sales,
          performance-score: new-performance,
          overall-score: new-overall,
          last-updated: stacks-block-height
        })
      )
    )

    (ok true)
  )
)

;; Update floor price for collection
(define-public (update-floor-price (collection-id uint) (new-floor-price uint))
  (let
    (
      (caller tx-sender)
      (collection-data (unwrap! (map-get? collections { collection-id: collection-id }) ERR-COLLECTION-NOT-FOUND))
    )
    ;; Only oracle or contract owner can update floor price
    (asserts! (or (is-active-oracle caller) (is-contract-owner)) ERR-NOT-AUTHORIZED)

    (map-set collections
      { collection-id: collection-id }
      (merge collection-data { floor-price: new-floor-price })
    )

    (ok true)
  )
)

;; ============================================
;; READ ONLY FUNCTIONS
;; ============================================

;; Get creator profile
(define-read-only (get-creator (creator principal))
  (map-get? creators { creator: creator })
)

;; Get creator's overall score
(define-read-only (get-creator-score (creator principal))
  (match (map-get? creators { creator: creator })
    creator-data (some (get overall-score creator-data))
    none
  )
)

;; Get creator's detailed scores
(define-read-only (get-creator-detailed-scores (creator principal))
  (match (map-get? creators { creator: creator })
    creator-data (some {
      authenticity: (get authenticity-score creator-data),
      royalty-compliance: (get royalty-compliance-score creator-data),
      performance: (get performance-score creator-data),
      overall: (get overall-score creator-data)
    })
    none
  )
)

;; Get collection data
(define-read-only (get-collection (collection-id uint))
  (map-get? collections { collection-id: collection-id })
)

;; Get collection verification status
(define-read-only (is-collection-verified (collection-id uint))
  (match (map-get? collections { collection-id: collection-id })
    collection-data (get is-verified collection-data)
    false
  )
)

;; Get oracle info
(define-read-only (get-oracle (oracle principal))
  (map-get? oracles { oracle: oracle })
)

;; Check if address is active oracle
(define-read-only (check-is-oracle (address principal))
  (is-active-oracle address)
)

;; Get verification record
(define-read-only (get-verification (verification-id uint))
  (map-get? verifications { verification-id: verification-id })
)

;; Get royalty payment info for collection
(define-read-only (get-royalty-payments (collection-id uint))
  (map-get? royalty-payments { collection-id: collection-id })
)

;; Get creator's collection by index
(define-read-only (get-creator-collection-at-index (creator principal) (index uint))
  (match (map-get? creator-collections { creator: creator, index: index })
    mapping (map-get? collections { collection-id: (get collection-id mapping) })
    none
  )
)

;; Get total statistics
(define-read-only (get-stats)
  {
    total-creators: (var-get total-creators),
    total-collections: (var-get total-collections),
    total-verifications: (var-get total-verifications)
  }
)

;; Check if creator is verified
(define-read-only (is-creator-verified (creator principal))
  (match (map-get? creators { creator: creator })
    creator-data (is-eq (get verification-status creator-data) VERIFICATION-APPROVED)
    false
  )
)

;; Get creator's royalty compliance rate
(define-read-only (get-royalty-compliance (creator principal))
  (match (map-get? creators { creator: creator })
    creator-data (some (get royalty-compliance-score creator-data))
    none
  )
)
