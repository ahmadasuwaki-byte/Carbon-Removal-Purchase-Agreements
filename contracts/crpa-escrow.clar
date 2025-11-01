;; crpa-escrow
;; Milestone-based escrow with deliverables and timeouts
;; Manages secure carbon removal purchase agreements with incremental fund releases

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-milestone (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-agreement-closed (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-timeout-not-reached (err u108))
(define-constant err-milestone-incomplete (err u109))
(define-constant err-milestone-completed (err u110))

;; Data Variables
(define-data-var agreement-nonce uint u0)

;; Data Maps
(define-map agreements
  { agreement-id: uint }
  {
    buyer: principal,
    seller: principal,
    total-amount: uint,
    locked-amount: uint,
    milestone-count: uint,
    completed-milestones: uint,
    status: (string-ascii 20),
    created-at: uint,
    timeout-blocks: uint
  }
)

(define-map milestones
  { agreement-id: uint, milestone-id: uint }
  {
    amount: uint,
    deliverable: (string-ascii 200),
    deadline: uint,
    completed: bool,
    verified: bool,
    released-at: uint
  }
)

(define-map escrow-balances
  { agreement-id: uint }
  { balance: uint }
)

;; Private Functions
(define-private (increment-nonce)
  (let ((current (var-get agreement-nonce)))
    (var-set agreement-nonce (+ current u1))
    current
  )
)

;; Read-only Functions
(define-read-only (get-agreement (agreement-id uint))
  (map-get? agreements { agreement-id: agreement-id })
)

(define-read-only (get-milestone (agreement-id uint) (milestone-id uint))
  (map-get? milestones { agreement-id: agreement-id, milestone-id: milestone-id })
)

(define-read-only (get-escrow-balance (agreement-id uint))
  (default-to { balance: u0 }
    (map-get? escrow-balances { agreement-id: agreement-id })
  )
)

(define-read-only (get-agreement-nonce)
  (var-get agreement-nonce)
)

(define-read-only (is-buyer (agreement-id uint) (address principal))
  (match (get-agreement agreement-id)
    agreement (is-eq (get buyer agreement) address)
    false
  )
)

(define-read-only (is-seller (agreement-id uint) (address principal))
  (match (get-agreement agreement-id)
    agreement (is-eq (get seller agreement) address)
    false
  )
)

(define-read-only (calculate-milestone-amount (total-amount uint) (milestone-count uint) (milestone-id uint))
  (/ total-amount milestone-count)
)

;; Public Functions
(define-public (create-agreement (seller principal) (total-amount uint) (milestone-count uint) (timeout-blocks uint))
  (let
    (
      (agreement-id (increment-nonce))
      (buyer tx-sender)
    )
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (> milestone-count u0) err-invalid-milestone)
    (asserts! (not (is-eq buyer seller)) err-unauthorized)
    
    (map-set agreements
      { agreement-id: agreement-id }
      {
        buyer: buyer,
        seller: seller,
        total-amount: total-amount,
        locked-amount: u0,
        milestone-count: milestone-count,
        completed-milestones: u0,
        status: "active",
        created-at: stacks-block-height,
        timeout-blocks: timeout-blocks
      }
    )
    
    (map-set escrow-balances
      { agreement-id: agreement-id }
      { balance: u0 }
    )
    
    (ok agreement-id)
  )
)

(define-public (fund-escrow (agreement-id uint) (amount uint))
  (let
    (
      (agreement (unwrap! (get-agreement agreement-id) err-not-found))
      (current-balance (get balance (get-escrow-balance agreement-id)))
    )
    (asserts! (is-eq tx-sender (get buyer agreement)) err-unauthorized)
    (asserts! (is-eq (get status agreement) "active") err-agreement-closed)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update escrow balance
    (map-set escrow-balances
      { agreement-id: agreement-id }
      { balance: (+ current-balance amount) }
    )
    
    ;; Update locked amount
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { locked-amount: (+ (get locked-amount agreement) amount) })
    )
    
    (ok true)
  )
)

(define-public (create-milestone (agreement-id uint) (milestone-id uint) (amount uint) (deliverable (string-ascii 200)) (deadline uint))
  (let
    (
      (agreement (unwrap! (get-agreement agreement-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get buyer agreement)) (is-eq tx-sender (get seller agreement))) err-unauthorized)
    (asserts! (< milestone-id (get milestone-count agreement)) err-invalid-milestone)
    (asserts! (is-none (get-milestone agreement-id milestone-id)) err-already-exists)
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set milestones
      { agreement-id: agreement-id, milestone-id: milestone-id }
      {
        amount: amount,
        deliverable: deliverable,
        deadline: deadline,
        completed: false,
        verified: false,
        released-at: u0
      }
    )
    
    (ok true)
  )
)

(define-public (mark-milestone-delivered (agreement-id uint) (milestone-id uint))
  (let
    (
      (agreement (unwrap! (get-agreement agreement-id) err-not-found))
      (milestone (unwrap! (get-milestone agreement-id milestone-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get seller agreement)) err-unauthorized)
    (asserts! (not (get completed milestone)) err-milestone-completed)
    
    (map-set milestones
      { agreement-id: agreement-id, milestone-id: milestone-id }
      (merge milestone { completed: true })
    )
    
    (ok true)
  )
)

(define-public (verify-milestone (agreement-id uint) (milestone-id uint))
  (let
    (
      (agreement (unwrap! (get-agreement agreement-id) err-not-found))
      (milestone (unwrap! (get-milestone agreement-id milestone-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get buyer agreement)) err-unauthorized)
    (asserts! (get completed milestone) err-milestone-incomplete)
    (asserts! (not (get verified milestone)) err-milestone-completed)
    
    (map-set milestones
      { agreement-id: agreement-id, milestone-id: milestone-id }
      (merge milestone { verified: true })
    )
    
    (ok true)
  )
)

(define-public (release-milestone-funds (agreement-id uint) (milestone-id uint))
  (let
    (
      (agreement (unwrap! (get-agreement agreement-id) err-not-found))
      (milestone (unwrap! (get-milestone agreement-id milestone-id) err-not-found))
      (escrow-balance (get balance (get-escrow-balance agreement-id)))
      (release-amount (get amount milestone))
    )
    (asserts! (is-eq tx-sender (get buyer agreement)) err-unauthorized)
    (asserts! (get verified milestone) err-milestone-incomplete)
    (asserts! (>= escrow-balance release-amount) err-insufficient-funds)
    
    ;; Transfer funds from contract to seller
    (try! (as-contract (stx-transfer? release-amount tx-sender (get seller agreement))))
    
    ;; Update escrow balance
    (map-set escrow-balances
      { agreement-id: agreement-id }
      { balance: (- escrow-balance release-amount) }
    )
    
    ;; Update milestone release info
    (map-set milestones
      { agreement-id: agreement-id, milestone-id: milestone-id }
      (merge milestone { released-at: stacks-block-height })
    )
    
    ;; Update completed milestones count
    (let ((new-completed (+ (get completed-milestones agreement) u1)))
      (map-set agreements
        { agreement-id: agreement-id }
        (merge agreement { completed-milestones: new-completed })
      )
      
      ;; Close agreement if all milestones completed
      (if (is-eq new-completed (get milestone-count agreement))
        (map-set agreements
          { agreement-id: agreement-id }
          (merge agreement { status: "completed", completed-milestones: new-completed })
        )
        true
      )
    )
    
    (ok true)
  )
)

(define-public (timeout-refund (agreement-id uint) (milestone-id uint))
  (let
    (
      (agreement (unwrap! (get-agreement agreement-id) err-not-found))
      (milestone (unwrap! (get-milestone agreement-id milestone-id) err-not-found))
      (escrow-balance (get balance (get-escrow-balance agreement-id)))
    )
    (asserts! (is-eq tx-sender (get buyer agreement)) err-unauthorized)
    (asserts! (not (get completed milestone)) err-milestone-completed)
    (asserts! (>= stacks-block-height (get deadline milestone)) err-timeout-not-reached)
    (asserts! (> escrow-balance u0) err-insufficient-funds)
    
    ;; Refund remaining funds to buyer
    (try! (as-contract (stx-transfer? escrow-balance tx-sender (get buyer agreement))))
    
    ;; Update escrow balance
    (map-set escrow-balances
      { agreement-id: agreement-id }
      { balance: u0 }
    )
    
    ;; Close agreement
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { status: "timeout" })
    )
    
    (ok true)
  )
)

(define-public (cancel-agreement (agreement-id uint))
  (let
    (
      (agreement (unwrap! (get-agreement agreement-id) err-not-found))
      (escrow-balance (get balance (get-escrow-balance agreement-id)))
    )
    (asserts! (or (is-eq tx-sender (get buyer agreement)) (is-eq tx-sender (get seller agreement))) err-unauthorized)
    (asserts! (is-eq (get status agreement) "active") err-agreement-closed)
    (asserts! (is-eq (get completed-milestones agreement) u0) err-milestone-completed)
    
    ;; Refund to buyer if funds locked
    (if (> escrow-balance u0)
      (try! (as-contract (stx-transfer? escrow-balance tx-sender (get buyer agreement))))
      true
    )
    
    ;; Update escrow balance
    (map-set escrow-balances
      { agreement-id: agreement-id }
      { balance: u0 }
    )
    
    ;; Close agreement
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { status: "cancelled" })
    )
    
    (ok true)
  )
)

;; title: crpa-escrow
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

