;; title: green-insurance
;; version: 1.0.0
;; summary: Parametric insurance for carbon offset project delivery risks
;; description: Smart contract providing automated insurance payouts based on
;; verifiable carbon offset project delivery metrics

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-funds (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-policy-expired (err u105))
(define-constant err-policy-inactive (err u106))
(define-constant err-unauthorized (err u107))
(define-constant err-claim-already-processed (err u108))
(define-constant err-threshold-not-met (err u109))
(define-constant err-invalid-oracle (err u110))

;; data vars
(define-data-var next-policy-id uint u1)
(define-data-var next-project-id uint u1)
(define-data-var oracle-address principal contract-owner)
(define-data-var pool-balance uint u0)

;; data maps
(define-map projects
  { project-id: uint }
  {
    owner: principal,
    name: (string-ascii 50),
    target-carbon-credits: uint,
    start-block: uint,
    end-block: uint,
    verified-credits: uint,
    active: bool
  }
)

(define-map policies
  { policy-id: uint }
  {
    project-id: uint,
    insured: principal,
    premium: uint,
    coverage-amount: uint,
    threshold-percentage: uint, ;; Minimum percentage of target to avoid payout (e.g., 80 = 80%)
    start-block: uint,
    end-block: uint,
    active: bool,
    claimed: bool
  }
)

(define-map policy-claims
  { policy-id: uint }
  {
    claim-amount: uint,
    claim-block: uint,
    processed: bool
  }
)

;; private functions
(define-private (calculate-payout (coverage uint) (target uint) (achieved uint) (threshold uint))
  (let
    (
      (achievement-percentage (/ (* achieved u100) target))
      (shortfall-percentage (- threshold achievement-percentage))
    )
    (if (<= achievement-percentage threshold)
      ;; Proportional payout based on shortfall
      (/ (* coverage shortfall-percentage) u100)
      u0
    )
  )
)

;; read only functions
(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

(define-read-only (get-claim (policy-id uint))
  (map-get? policy-claims { policy-id: policy-id })
)

(define-read-only (get-pool-balance)
  (ok (var-get pool-balance))
)

(define-read-only (get-oracle-address)
  (ok (var-get oracle-address))
)

(define-read-only (get-next-policy-id)
  (ok (var-get next-policy-id))
)

(define-read-only (get-next-project-id)
  (ok (var-get next-project-id))
)

;; public functions

;; Register a new carbon offset project
(define-public (register-project
    (name (string-ascii 50))
    (target-carbon-credits uint)
    (duration-blocks uint))
  (let
    (
      (project-id (var-get next-project-id))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (> target-carbon-credits u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)

    (map-set projects
      { project-id: project-id }
      {
        owner: tx-sender,
        name: name,
        target-carbon-credits: target-carbon-credits,
        start-block: start-block,
        end-block: end-block,
        verified-credits: u0,
        active: true
      }
    )
    (var-set next-project-id (+ project-id u1))
    (ok project-id)
  )
)

;; Create an insurance policy for a project
(define-public (create-policy
    (project-id uint)
    (coverage-amount uint)
    (premium uint)
    (threshold-percentage uint)
    (duration-blocks uint))
  (let
    (
      (policy-id (var-get next-policy-id))
      (project (unwrap! (get-project project-id) err-not-found))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (get active project) err-policy-inactive)
    (asserts! (> coverage-amount u0) err-invalid-amount)
    (asserts! (> premium u0) err-invalid-amount)
    (asserts! (and (> threshold-percentage u0) (<= threshold-percentage u100)) err-invalid-amount)

    ;; Transfer premium to contract
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))

    ;; Add premium to pool
    (var-set pool-balance (+ (var-get pool-balance) premium))

    (map-set policies
      { policy-id: policy-id }
      {
        project-id: project-id,
        insured: tx-sender,
        premium: premium,
        coverage-amount: coverage-amount,
        threshold-percentage: threshold-percentage,
        start-block: start-block,
        end-block: end-block,
        active: true,
        claimed: false
      }
    )
    (var-set next-policy-id (+ policy-id u1))
    (ok policy-id)
  )
)

;; Oracle function to update verified carbon credits for a project
(define-public (update-verified-credits (project-id uint) (verified-credits uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get oracle-address)) err-invalid-oracle)
    (asserts! (get active project) err-policy-inactive)

    (map-set projects
      { project-id: project-id }
      (merge project { verified-credits: verified-credits })
    )
    (ok true)
  )
)

;; Submit a claim for insurance payout
(define-public (submit-claim (policy-id uint))
  (let
    (
      (policy (unwrap! (get-policy policy-id) err-not-found))
      (project (unwrap! (get-project (get project-id policy)) err-not-found))
      (target (get target-carbon-credits project))
      (achieved (get verified-credits project))
      (threshold (get threshold-percentage policy))
      (coverage (get coverage-amount policy))
      (payout-amount (calculate-payout coverage target achieved threshold))
    )
    (asserts! (is-eq tx-sender (get insured policy)) err-unauthorized)
    (asserts! (get active policy) err-policy-inactive)
    (asserts! (not (get claimed policy)) err-claim-already-processed)
    (asserts! (>= stacks-block-height (get end-block project)) err-policy-expired)
    (asserts! (> payout-amount u0) err-threshold-not-met)
    (asserts! (>= (var-get pool-balance) payout-amount) err-insufficient-funds)

    ;; Mark policy as claimed
    (map-set policies
      { policy-id: policy-id }
      (merge policy { claimed: true, active: false })
    )

    ;; Record claim
    (map-set policy-claims
      { policy-id: policy-id }
      {
        claim-amount: payout-amount,
        claim-block: stacks-block-height,
        processed: true
      }
    )

    ;; Process payout
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get insured policy))))
    (var-set pool-balance (- (var-get pool-balance) payout-amount))

    (ok payout-amount)
  )
)

;; Deactivate a project (owner only)
(define-public (deactivate-project (project-id uint))
  (let
    (
      (project (unwrap! (get-project project-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner project)) err-unauthorized)

    (map-set projects
      { project-id: project-id }
      (merge project { active: false })
    )
    (ok true)
  )
)

;; Cancel a policy (insured only, before expiration)
(define-public (cancel-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (get-policy policy-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get insured policy)) err-unauthorized)
    (asserts! (get active policy) err-policy-inactive)
    (asserts! (< stacks-block-height (get end-block policy)) err-policy-expired)

    (map-set policies
      { policy-id: policy-id }
      (merge policy { active: false })
    )
    (ok true)
  )
)

;; Update oracle address (contract owner only)
(define-public (set-oracle-address (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set oracle-address new-oracle)
    (ok true)
  )
)

;; Add funds to insurance pool (contract owner only)
(define-public (add-pool-funds (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)

    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set pool-balance (+ (var-get pool-balance) amount))
    (ok true)
  )
)
