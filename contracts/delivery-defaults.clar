;; delivery-defaults
;; Default resolution, slashing, and buyer reimbursement
;; Handles default scenarios in carbon removal purchase agreements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-unauthorized (err u302))
(define-constant err-invalid-amount (err u303))
(define-constant err-already-defaulted (err u304))
(define-constant err-not-in-default (err u305))
(define-constant err-already-resolved (err u306))
(define-constant err-insufficient-evidence (err u307))
(define-constant err-invalid-penalty (err u308))
(define-constant err-dispute-pending (err u309))
(define-constant err-invalid-resolution (err u310))

;; Default types
(define-constant default-type-delivery "delivery-failure")
(define-constant default-type-quality "quality-failure")
(define-constant default-type-verification "verification-failure")
(define-constant default-type-fraud "fraud")

;; Resolution status
(define-constant resolution-pending "pending")
(define-constant resolution-investigating "investigating")
(define-constant resolution-resolved "resolved")
(define-constant resolution-appealed "appealed")

;; Data Variables
(define-data-var default-nonce uint u0)
(define-data-var dispute-nonce uint u0)
(define-data-var base-penalty-rate uint u20)

;; Data Maps
(define-map defaults
  { default-id: uint }
  {
    agreement-id: uint,
    milestone-id: uint,
    defaulting-party: principal,
    non-defaulting-party: principal,
    default-type: (string-ascii 30),
    declared-at: uint,
    declared-by: principal,
    evidence: (string-ascii 500),
    amount-at-risk: uint,
    status: (string-ascii 20),
    resolved: bool,
    resolution-block: uint
  }
)

(define-map penalties
  { default-id: uint }
  {
    base-amount: uint,
    penalty-rate: uint,
    total-penalty: uint,
    slashed-amount: uint,
    reimbursed-amount: uint,
    penalty-paid: bool
  }
)

(define-map disputes
  { dispute-id: uint }
  {
    default-id: uint,
    disputing-party: principal,
    reason: (string-ascii 300),
    counter-evidence: (string-ascii 500),
    filed-at: uint,
    resolved: bool,
    ruling: (string-ascii 100),
    resolved-at: uint
  }
)

(define-map slashing-pool
  { party: principal }
  { total-slashed: uint, reimbursements-received: uint }
)

(define-map reimbursement-claims
  { agreement-id: uint, claimant: principal }
  { amount: uint, claimed: bool, paid: bool }
)

;; Private Functions
(define-private (increment-default-nonce)
  (let ((current (var-get default-nonce)))
    (var-set default-nonce (+ current u1))
    current
  )
)

(define-private (increment-dispute-nonce)
  (let ((current (var-get dispute-nonce)))
    (var-set dispute-nonce (+ current u1))
    current
  )
)

(define-private (calculate-penalty (base-amount uint) (penalty-rate uint))
  (/ (* base-amount penalty-rate) u100)
)

(define-private (is-valid-default-type (default-type (string-ascii 30)))
  (or
    (is-eq default-type default-type-delivery)
    (or
      (is-eq default-type default-type-quality)
      (or
        (is-eq default-type default-type-verification)
        (is-eq default-type default-type-fraud)
      )
    )
  )
)

;; Read-only Functions
(define-read-only (get-default (default-id uint))
  (map-get? defaults { default-id: default-id })
)

(define-read-only (get-penalty (default-id uint))
  (map-get? penalties { default-id: default-id })
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-slashing-record (party principal))
  (default-to
    { total-slashed: u0, reimbursements-received: u0 }
    (map-get? slashing-pool { party: party })
  )
)

(define-read-only (get-reimbursement-claim (agreement-id uint) (claimant principal))
  (map-get? reimbursement-claims { agreement-id: agreement-id, claimant: claimant })
)

(define-read-only (is-in-default (agreement-id uint))
  ;; This would check if there's an unresolved default for the agreement
  ;; Simplified for this implementation
  true
)

(define-read-only (get-base-penalty-rate)
  (var-get base-penalty-rate)
)

;; Public Functions
(define-public (declare-default 
  (agreement-id uint) 
  (milestone-id uint) 
  (defaulting-party principal)
  (non-defaulting-party principal)
  (default-type (string-ascii 30))
  (evidence (string-ascii 500))
  (amount-at-risk uint)
)
  (let
    (
      (default-id (increment-default-nonce))
    )
    (asserts! (is-valid-default-type default-type) err-invalid-resolution)
    (asserts! (> amount-at-risk u0) err-invalid-amount)
    (asserts! (not (is-eq defaulting-party non-defaulting-party)) err-unauthorized)
    (asserts! (or (is-eq tx-sender defaulting-party) (is-eq tx-sender non-defaulting-party)) err-unauthorized)
    
    ;; Create default record
    (map-set defaults
      { default-id: default-id }
      {
        agreement-id: agreement-id,
        milestone-id: milestone-id,
        defaulting-party: defaulting-party,
        non-defaulting-party: non-defaulting-party,
        default-type: default-type,
        declared-at: stacks-block-height,
        declared-by: tx-sender,
        evidence: evidence,
        amount-at-risk: amount-at-risk,
        status: resolution-pending,
        resolved: false,
        resolution-block: u0
      }
    )
    
    ;; Calculate penalty
    (let
      (
        (penalty-rate (var-get base-penalty-rate))
        (penalty-amount (calculate-penalty amount-at-risk penalty-rate))
      )
      (map-set penalties
        { default-id: default-id }
        {
          base-amount: amount-at-risk,
          penalty-rate: penalty-rate,
          total-penalty: penalty-amount,
          slashed-amount: u0,
          reimbursed-amount: u0,
          penalty-paid: false
        }
      )
    )
    
    (ok default-id)
  )
)

(define-public (investigate-default (default-id uint))
  (let
    (
      (default-record (unwrap! (get-default default-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved default-record)) err-already-resolved)
    (asserts! (is-eq (get status default-record) resolution-pending) err-invalid-resolution)
    
    (map-set defaults
      { default-id: default-id }
      (merge default-record { status: resolution-investigating })
    )
    
    (ok true)
  )
)

(define-public (apply-slashing (default-id uint) (slash-amount uint))
  (let
    (
      (default-record (unwrap! (get-default default-id) err-not-found))
      (penalty-record (unwrap! (get-penalty default-id) err-not-found))
      (defaulting-party (get defaulting-party default-record))
      (current-slashing (get-slashing-record defaulting-party))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved default-record)) err-already-resolved)
    (asserts! (<= slash-amount (get amount-at-risk default-record)) err-invalid-amount)
    
    ;; Update penalty record
    (map-set penalties
      { default-id: default-id }
      (merge penalty-record { 
        slashed-amount: slash-amount,
        penalty-paid: true
      })
    )
    
    ;; Update slashing pool for defaulting party
    (map-set slashing-pool
      { party: defaulting-party }
      (merge current-slashing {
        total-slashed: (+ (get total-slashed current-slashing) slash-amount)
      })
    )
    
    (ok true)
  )
)

(define-public (process-reimbursement (default-id uint) (reimbursement-amount uint))
  (let
    (
      (default-record (unwrap! (get-default default-id) err-not-found))
      (penalty-record (unwrap! (get-penalty default-id) err-not-found))
      (non-defaulting-party (get non-defaulting-party default-record))
      (agreement-id (get agreement-id default-record))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved default-record)) err-already-resolved)
    (asserts! (<= reimbursement-amount (get slashed-amount penalty-record)) err-invalid-amount)
    
    ;; Create reimbursement claim
    (map-set reimbursement-claims
      { agreement-id: agreement-id, claimant: non-defaulting-party }
      {
        amount: reimbursement-amount,
        claimed: true,
        paid: false
      }
    )
    
    ;; Update penalty record
    (map-set penalties
      { default-id: default-id }
      (merge penalty-record { reimbursed-amount: reimbursement-amount })
    )
    
    (ok true)
  )
)

(define-public (claim-reimbursement (agreement-id uint))
  (let
    (
      (claim (unwrap! (get-reimbursement-claim agreement-id tx-sender) err-not-found))
    )
    (asserts! (get claimed claim) err-not-found)
    (asserts! (not (get paid claim)) err-already-resolved)
    (asserts! (> (get amount claim) u0) err-invalid-amount)
    
    ;; Transfer reimbursement (in production, this would transfer from slashing pool)
    ;; For now, we just mark it as paid
    (map-set reimbursement-claims
      { agreement-id: agreement-id, claimant: tx-sender }
      (merge claim { paid: true })
    )
    
    ;; Update slashing pool
    (let
      ((current-slashing (get-slashing-record tx-sender)))
      (map-set slashing-pool
        { party: tx-sender }
        (merge current-slashing {
          reimbursements-received: (+ (get reimbursements-received current-slashing) (get amount claim))
        })
      )
    )
    
    (ok (get amount claim))
  )
)

(define-public (file-dispute (default-id uint) (reason (string-ascii 300)) (counter-evidence (string-ascii 500)))
  (let
    (
      (default-record (unwrap! (get-default default-id) err-not-found))
      (dispute-id (increment-dispute-nonce))
    )
    (asserts! (not (get resolved default-record)) err-already-resolved)
    (asserts! (or 
      (is-eq tx-sender (get defaulting-party default-record))
      (is-eq tx-sender (get non-defaulting-party default-record))
    ) err-unauthorized)
    
    ;; Create dispute record
    (map-set disputes
      { dispute-id: dispute-id }
      {
        default-id: default-id,
        disputing-party: tx-sender,
        reason: reason,
        counter-evidence: counter-evidence,
        filed-at: stacks-block-height,
        resolved: false,
        ruling: "",
        resolved-at: u0
      }
    )
    
    ;; Update default status
    (map-set defaults
      { default-id: default-id }
      (merge default-record { status: resolution-appealed })
    )
    
    (ok dispute-id)
  )
)

(define-public (resolve-dispute (dispute-id uint) (ruling (string-ascii 100)))
  (let
    (
      (dispute-record (unwrap! (get-dispute dispute-id) err-not-found))
      (default-id (get default-id dispute-record))
      (default-record (unwrap! (get-default default-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved dispute-record)) err-already-resolved)
    
    ;; Update dispute
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute-record {
        resolved: true,
        ruling: ruling,
        resolved-at: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (resolve-default (default-id uint))
  (let
    (
      (default-record (unwrap! (get-default default-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get resolved default-record)) err-already-resolved)
    
    (map-set defaults
      { default-id: default-id }
      (merge default-record {
        resolved: true,
        status: resolution-resolved,
        resolution-block: stacks-block-height
      })
    )
    
    (ok true)
  )
)

(define-public (set-base-penalty-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-rate u100) err-invalid-penalty)
    
    (var-set base-penalty-rate new-rate)
    (ok true)
  )
)

(define-public (get-default-summary (default-id uint))
  (let
    (
      (default-record (get-default default-id))
      (penalty-record (get-penalty default-id))
    )
    (ok {
      default-info: default-record,
      penalty-info: penalty-record
    })
  )
)

;; title: delivery-defaults
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

