;; WorkBridge
;; A decentralized freelance payment escrow system with phase-based releases
;; Contract allows employers to create jobs, contractors to accept them,
;; and implements a phase-based payment system with arbitration resolution

;; Constants
(define-constant contract-admin tx-sender)
(define-constant err-admin-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-wrong-status (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-percentage (err u106))
(define-constant err-invalid-input (err u107))
(define-constant err-invalid-arbitrator (err u108))

;; Job status types
(define-data-var job-counter uint u0)

;; Data Structures
(define-map jobs 
    { job-id: uint }
    {
        employer: principal,
        contractor: (optional principal),
        total-payment: uint,
        phase-count: uint,
        job-details: (string-utf8 500),
        current-status: (string-ascii 20),
        arbitrator: principal,
        created-block: uint
    }
)

(define-map phases
    { job-id: uint, phase-id: uint }
    {
        payment-amount: uint,
        phase-details: (string-utf8 256),
        current-status: (string-ascii 20),
        work-evidence: (optional (string-utf8 500))
    }
)

(define-map job-escrow
    { job-id: uint }
    { 
        locked-amount: uint,
        paid-out: uint
    }
)

(define-map arbitrations
    { job-id: uint }
    {
        started-by: principal,
        dispute-reason: (string-utf8 500),
        arbitrator-fee: uint,
        is-resolved: bool
    }
)

;; Input validation helpers
(define-private (is-valid-string (input (string-utf8 500)))
    (and (> (len input) u0) (<= (len input) u500))
)

(define-private (is-valid-description (input (string-utf8 256)))
    (and (> (len input) u0) (<= (len input) u256))
)

(define-private (is-valid-arbitrator (arbitrator principal))
    (not (is-eq arbitrator tx-sender))
)

(define-private (job-exists (job-id uint))
    (is-some (map-get? jobs {job-id: job-id}))
)

;; Read-only functions
(define-read-only (get-job-info (job-id uint))
    (begin
        (asserts! (job-exists job-id) err-not-found)
        (ok (unwrap! (map-get? jobs {job-id: job-id}) err-not-found))
    )
)

(define-read-only (get-phase-info (job-id uint) (phase-id uint))
    (begin
        (asserts! (job-exists job-id) err-not-found)
        (ok (unwrap! (map-get? phases {job-id: job-id, phase-id: phase-id}) err-not-found))
    )
)

(define-read-only (get-escrow-info (job-id uint))
    (begin
        (asserts! (job-exists job-id) err-not-found)
        (ok (unwrap! (map-get? job-escrow {job-id: job-id}) err-not-found))
    )
)

;; Public functions
(define-public (create-job (job-details (string-utf8 500)) (total-payment uint) (phase-count uint) (arbitrator principal))
    (let
        (
            (job-id (+ (var-get job-counter) u1))
            (sanitized-details job-details)
            (validated-arbitrator arbitrator)
        )
        (asserts! (> total-payment u0) err-invalid-input)
        (asserts! (> phase-count u0) err-invalid-input)
        (asserts! (is-valid-string sanitized-details) err-invalid-input)
        (asserts! (is-valid-arbitrator validated-arbitrator) err-invalid-arbitrator)
        
        (try! (stx-transfer? total-payment tx-sender (as-contract tx-sender)))
        
        (map-set jobs
            {job-id: job-id}
            {
                employer: tx-sender,
                contractor: none,
                total-payment: total-payment,
                phase-count: phase-count,
                job-details: sanitized-details,
                current-status: "open",
                arbitrator: validated-arbitrator,
                created-block: block-height
            }
        )
        
        (map-set job-escrow
            {job-id: job-id}
            {
                locked-amount: total-payment,
                paid-out: u0
            }
        )
        
        (var-set job-counter job-id)
        (ok job-id)
    )
)

(define-public (accept-job (job-id uint))
    (let
        (
            (validated-job-id job-id)
        )
        (asserts! (job-exists validated-job-id) err-not-found)
        (let
            (
                (job (unwrap! (map-get? jobs {job-id: validated-job-id}) err-not-found))
            )
            (asserts! (is-eq (get current-status job) "open") err-wrong-status)
            (asserts! (is-none (get contractor job)) err-already-exists)
            
            (map-set jobs
                {job-id: validated-job-id}
                (merge job {
                    contractor: (some tx-sender),
                    current-status: "in-progress"
                })
            )
            (ok true)
        )
    )
)

(define-public (submit-phase (job-id uint) (phase-id uint) (work-evidence (string-utf8 500)))
    (let
        (
            (validated-job-id job-id)
            (validated-phase-id phase-id)
            (sanitized-evidence work-evidence)
        )
        (asserts! (job-exists validated-job-id) err-not-found)
        (asserts! (is-valid-string sanitized-evidence) err-invalid-input)
        
        (let
            (
                (job (unwrap! (map-get? jobs {job-id: validated-job-id}) err-not-found))
                (phase (unwrap! (map-get? phases {job-id: validated-job-id, phase-id: validated-phase-id}) err-not-found))
            )
            (asserts! (is-eq (some tx-sender) (get contractor job)) err-unauthorized)
            (asserts! (is-eq (get current-status phase) "pending") err-wrong-status)
            
            (map-set phases
                {job-id: validated-job-id, phase-id: validated-phase-id}
                (merge phase {
                    current-status: "submitted",
                    work-evidence: (some sanitized-evidence)
                })
            )
            (ok true)
        )
    )
)

(define-public (approve-phase (job-id uint) (phase-id uint))
    (let
        (
            (validated-job-id job-id)
            (validated-phase-id phase-id)
        )
        (asserts! (job-exists validated-job-id) err-not-found)
        
        (let
            (
                (job (unwrap! (map-get? jobs {job-id: validated-job-id}) err-not-found))
                (phase (unwrap! (map-get? phases {job-id: validated-job-id, phase-id: validated-phase-id}) err-not-found))
                (escrow (unwrap! (map-get? job-escrow {job-id: validated-job-id}) err-not-found))
            )
            (asserts! (is-eq tx-sender (get employer job)) err-unauthorized)
            (asserts! (is-eq (get current-status phase) "submitted") err-wrong-status)
            
            ;; Release payment
            (try! (as-contract (stx-transfer? 
                (get payment-amount phase)
                tx-sender
                (unwrap! (get contractor job) err-not-found)
            )))
            
            ;; Update phase and escrow
            (map-set phases
                {job-id: validated-job-id, phase-id: validated-phase-id}
                (merge phase {current-status: "completed"})
            )
            
            (map-set job-escrow
                {job-id: validated-job-id}
                {
                    locked-amount: (- (get locked-amount escrow) (get payment-amount phase)),
                    paid-out: (+ (get paid-out escrow) (get payment-amount phase))
                }
            )
            
            (ok true)
        )
    )
)

(define-public (start-arbitration (job-id uint) (dispute-reason (string-utf8 500)))
    (let
        (
            (validated-job-id job-id)
            (sanitized-reason dispute-reason)
        )
        (asserts! (job-exists validated-job-id) err-not-found)
        (asserts! (is-valid-string sanitized-reason) err-invalid-input)
        
        (let
            (
                (job (unwrap! (map-get? jobs {job-id: validated-job-id}) err-not-found))
                (arbitrator-fee (/ (get total-payment job) u20)) ;; 5% fee
            )
            (asserts! (or 
                (is-eq tx-sender (get employer job))
                (is-eq (some tx-sender) (get contractor job))
            ) err-unauthorized)
            
            (map-set arbitrations
                {job-id: validated-job-id}
                {
                    started-by: tx-sender,
                    dispute-reason: sanitized-reason,
                    arbitrator-fee: arbitrator-fee,
                    is-resolved: false
                }
            )
            
            (map-set jobs
                {job-id: validated-job-id}
                (merge job {current-status: "disputed"})
            )
            
            (ok true)
        )
    )
)

(define-public (resolve-arbitration 
    (job-id uint) 
    (employer-percentage uint)
    (contractor-percentage uint))
    (let
        (
            (validated-job-id job-id)
        )
        (asserts! (job-exists validated-job-id) err-not-found)
        (asserts! (is-eq (+ employer-percentage contractor-percentage) u100) err-invalid-percentage)
        
        (let
            (
                (job (unwrap! (map-get? jobs {job-id: validated-job-id}) err-not-found))
                (escrow (unwrap! (map-get? job-escrow {job-id: validated-job-id}) err-not-found))
                (arbitration (unwrap! (map-get? arbitrations {job-id: validated-job-id}) err-not-found))
            )
            (asserts! (is-eq tx-sender (get arbitrator job)) err-unauthorized)
            
            ;; Calculate amounts
            (let
                (
                    (remaining-balance (get locked-amount escrow))
                    (employer-amount (/ (* remaining-balance employer-percentage) u100))
                    (contractor-amount (/ (* remaining-balance contractor-percentage) u100))
                )
                ;; Transfer funds
                (try! (as-contract (stx-transfer? employer-amount tx-sender (get employer job))))
                (try! (as-contract (stx-transfer? contractor-amount tx-sender (unwrap! (get contractor job) err-not-found))))
                (try! (as-contract (stx-transfer? (get arbitrator-fee arbitration) tx-sender (get arbitrator job))))
                
                ;; Update job status
                (map-set jobs
                    {job-id: validated-job-id}
                    (merge job {current-status: "resolved"})
                )
                
                (map-set arbitrations
                    {job-id: validated-job-id}
                    (merge arbitration {is-resolved: true})
                )
                
                (ok true)
            )
        )
    )
)

;; Initialize phase
(define-public (set-phase 
    (job-id uint) 
    (phase-id uint)
    (payment-amount uint)
    (phase-details (string-utf8 256)))
    (let
        (
            (validated-job-id job-id)
            (validated-phase-id phase-id)
            (validated-amount payment-amount)
            (sanitized-details phase-details)
        )
        (asserts! (job-exists validated-job-id) err-not-found)
        (asserts! (> validated-amount u0) err-invalid-input)
        (asserts! (is-valid-description sanitized-details) err-invalid-input)
        
        (let
            (
                (job (unwrap! (map-get? jobs {job-id: validated-job-id}) err-not-found))
            )
            (asserts! (is-eq tx-sender (get employer job)) err-unauthorized)
            (asserts! (< validated-phase-id (get phase-count job)) err-invalid-input)
            
            (map-set phases
                {job-id: validated-job-id, phase-id: validated-phase-id}
                {
                    payment-amount: validated-amount,
                    phase-details: sanitized-details,
                    current-status: "pending",
                    work-evidence: none
                }
            )
            (ok true)
        )
    )
)