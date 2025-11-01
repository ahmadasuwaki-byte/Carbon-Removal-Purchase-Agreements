;; mrv-attestation
;; Verifier attestations for permanence, leakage, and additionality
;; Provides Monitoring, Reporting, and Verification (MRV) oracle functionality

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-verifier (err u203))
(define-constant err-already-verified (err u204))
(define-constant err-verifier-exists (err u205))
(define-constant err-verifier-not-active (err u206))
(define-constant err-invalid-attestation (err u207))
(define-constant err-insufficient-consensus (err u208))
(define-constant err-attestation-exists (err u209))

;; Attestation types
(define-constant attestation-permanence "permanence")
(define-constant attestation-leakage "leakage")
(define-constant attestation-additionality "additionality")

;; Data Variables
(define-data-var verifier-count uint u0)
(define-data-var attestation-nonce uint u0)
(define-data-var consensus-threshold uint u2)

;; Data Maps
(define-map verifiers
  { verifier: principal }
  {
    name: (string-ascii 50),
    active: bool,
    registered-at: uint,
    attestation-count: uint,
    reputation-score: uint
  }
)

(define-map attestations
  { attestation-id: uint }
  {
    agreement-id: uint,
    milestone-id: uint,
    verifier: principal,
    attestation-type: (string-ascii 20),
    result: bool,
    confidence-score: uint,
    evidence: (string-ascii 500),
    timestamp: uint,
    verified: bool
  }
)

(define-map milestone-attestations
  { agreement-id: uint, milestone-id: uint, attestation-type: (string-ascii 20) }
  {
    positive-count: uint,
    negative-count: uint,
    total-count: uint,
    consensus-reached: bool,
    final-result: bool
  }
)

(define-map verifier-attestations
  { agreement-id: uint, milestone-id: uint, verifier: principal }
  { 
    permanence-submitted: bool,
    leakage-submitted: bool,
    additionality-submitted: bool
  }
)

;; Private Functions
(define-private (increment-attestation-nonce)
  (let ((current (var-get attestation-nonce)))
    (var-set attestation-nonce (+ current u1))
    current
  )
)

(define-private (is-valid-attestation-type (attestation-type (string-ascii 20)))
  (or
    (is-eq attestation-type attestation-permanence)
    (or
      (is-eq attestation-type attestation-leakage)
      (is-eq attestation-type attestation-additionality)
    )
  )
)

;; Read-only Functions
(define-read-only (get-verifier (verifier principal))
  (map-get? verifiers { verifier: verifier })
)

(define-read-only (get-attestation (attestation-id uint))
  (map-get? attestations { attestation-id: attestation-id })
)

(define-read-only (get-milestone-attestation-status (agreement-id uint) (milestone-id uint) (attestation-type (string-ascii 20)))
  (map-get? milestone-attestations 
    { agreement-id: agreement-id, milestone-id: milestone-id, attestation-type: attestation-type }
  )
)

(define-read-only (get-verifier-submission-status (agreement-id uint) (milestone-id uint) (verifier principal))
  (default-to
    { permanence-submitted: false, leakage-submitted: false, additionality-submitted: false }
    (map-get? verifier-attestations
      { agreement-id: agreement-id, milestone-id: milestone-id, verifier: verifier }
    )
  )
)

(define-read-only (is-verifier-active (verifier principal))
  (match (get-verifier verifier)
    verifier-data (get active verifier-data)
    false
  )
)

(define-read-only (get-verifier-count)
  (var-get verifier-count)
)

(define-read-only (get-consensus-threshold)
  (var-get consensus-threshold)
)

(define-read-only (has-consensus (agreement-id uint) (milestone-id uint) (attestation-type (string-ascii 20)))
  (match (get-milestone-attestation-status agreement-id milestone-id attestation-type)
    status (get consensus-reached status)
    false
  )
)

;; Public Functions
(define-public (register-verifier (verifier principal) (name (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (get-verifier verifier)) err-verifier-exists)
    
    (map-set verifiers
      { verifier: verifier }
      {
        name: name,
        active: true,
        registered-at: stacks-block-height,
        attestation-count: u0,
        reputation-score: u100
      }
    )
    
    (var-set verifier-count (+ (var-get verifier-count) u1))
    (ok true)
  )
)

(define-public (deactivate-verifier (verifier principal))
  (let
    (
      (verifier-data (unwrap! (get-verifier verifier) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active verifier-data) err-verifier-not-active)
    
    (map-set verifiers
      { verifier: verifier }
      (merge verifier-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (reactivate-verifier (verifier principal))
  (let
    (
      (verifier-data (unwrap! (get-verifier verifier) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get active verifier-data)) err-verifier-not-active)
    
    (map-set verifiers
      { verifier: verifier }
      (merge verifier-data { active: true })
    )
    
    (ok true)
  )
)

(define-public (submit-attestation 
  (agreement-id uint) 
  (milestone-id uint) 
  (attestation-type (string-ascii 20)) 
  (result bool) 
  (confidence-score uint)
  (evidence (string-ascii 500))
)
  (let
    (
      (attestation-id (increment-attestation-nonce))
      (verifier-data (unwrap! (get-verifier tx-sender) err-invalid-verifier))
      (submission-status (get-verifier-submission-status agreement-id milestone-id tx-sender))
    )
    (asserts! (get active verifier-data) err-verifier-not-active)
    (asserts! (is-valid-attestation-type attestation-type) err-invalid-attestation)
    (asserts! (<= confidence-score u100) err-invalid-attestation)
    
    ;; Check if already submitted for this type
    (asserts! 
      (if (is-eq attestation-type attestation-permanence)
        (not (get permanence-submitted submission-status))
        (if (is-eq attestation-type attestation-leakage)
          (not (get leakage-submitted submission-status))
          (not (get additionality-submitted submission-status))
        )
      )
      err-attestation-exists
    )
    
    ;; Create attestation record
    (map-set attestations
      { attestation-id: attestation-id }
      {
        agreement-id: agreement-id,
        milestone-id: milestone-id,
        verifier: tx-sender,
        attestation-type: attestation-type,
        result: result,
        confidence-score: confidence-score,
        evidence: evidence,
        timestamp: stacks-block-height,
        verified: true
      }
    )
    
    ;; Update verifier submission status
    (map-set verifier-attestations
      { agreement-id: agreement-id, milestone-id: milestone-id, verifier: tx-sender }
      (if (is-eq attestation-type attestation-permanence)
        (merge submission-status { permanence-submitted: true })
        (if (is-eq attestation-type attestation-leakage)
          (merge submission-status { leakage-submitted: true })
          (merge submission-status { additionality-submitted: true })
        )
      )
    )
    
    ;; Update verifier stats
    (map-set verifiers
      { verifier: tx-sender }
      (merge verifier-data { attestation-count: (+ (get attestation-count verifier-data) u1) })
    )
    
    ;; Update milestone attestation counts
    (let
      (
        (current-status (default-to
          { positive-count: u0, negative-count: u0, total-count: u0, consensus-reached: false, final-result: false }
          (get-milestone-attestation-status agreement-id milestone-id attestation-type)
        ))
        (new-positive (if result (+ (get positive-count current-status) u1) (get positive-count current-status)))
        (new-negative (if result (get negative-count current-status) (+ (get negative-count current-status) u1)))
        (new-total (+ (get total-count current-status) u1))
      )
      
      ;; Check for consensus
      (let
        (
          (threshold (var-get consensus-threshold))
          (has-positive-consensus (>= new-positive threshold))
          (has-negative-consensus (>= new-negative threshold))
          (consensus-reached (or has-positive-consensus has-negative-consensus))
          (final-result has-positive-consensus)
        )
        
        (map-set milestone-attestations
          { agreement-id: agreement-id, milestone-id: milestone-id, attestation-type: attestation-type }
          {
            positive-count: new-positive,
            negative-count: new-negative,
            total-count: new-total,
            consensus-reached: consensus-reached,
            final-result: final-result
          }
        )
      )
    )
    
    (ok attestation-id)
  )
)

(define-public (update-verifier-reputation (verifier principal) (new-score uint))
  (let
    (
      (verifier-data (unwrap! (get-verifier verifier) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-score u100) err-invalid-attestation)
    
    (map-set verifiers
      { verifier: verifier }
      (merge verifier-data { reputation-score: new-score })
    )
    
    (ok true)
  )
)

(define-public (set-consensus-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-threshold u0) err-invalid-attestation)
    
    (var-set consensus-threshold new-threshold)
    (ok true)
  )
)

(define-public (verify-all-attestations (agreement-id uint) (milestone-id uint))
  (let
    (
      (permanence-status (get-milestone-attestation-status agreement-id milestone-id attestation-permanence))
      (leakage-status (get-milestone-attestation-status agreement-id milestone-id attestation-leakage))
      (additionality-status (get-milestone-attestation-status agreement-id milestone-id attestation-additionality))
    )
    ;; Check if all three attestation types have reached consensus
    (asserts!
      (and
        (is-some permanence-status)
        (and
          (is-some leakage-status)
          (is-some additionality-status)
        )
      )
      err-insufficient-consensus
    )
    
    (let
      (
        (perm (unwrap-panic permanence-status))
        (leak (unwrap-panic leakage-status))
        (add (unwrap-panic additionality-status))
      )
      (asserts!
        (and
          (get consensus-reached perm)
          (and
            (get consensus-reached leak)
            (get consensus-reached add)
          )
        )
        err-insufficient-consensus
      )
      
      ;; Return true only if all three attestations are positive
      (ok (and (get final-result perm) (and (get final-result leak) (get final-result add))))
    )
  )
)

(define-public (get-attestation-summary (agreement-id uint) (milestone-id uint))
  (let
    (
      (permanence-status (get-milestone-attestation-status agreement-id milestone-id attestation-permanence))
      (leakage-status (get-milestone-attestation-status agreement-id milestone-id attestation-leakage))
      (additionality-status (get-milestone-attestation-status agreement-id milestone-id attestation-additionality))
    )
    (ok {
      permanence: permanence-status,
      leakage: leakage-status,
      additionality: additionality-status
    })
  )
)

;; title: mrv-attestation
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

