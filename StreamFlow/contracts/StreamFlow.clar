;; StreamFlow - Continuous Payment Streaming Protocol
;; A decentralized solution for automated money streams

;; Error definitions
(define-constant ERROR-NOT-AUTHORIZED (err u2001))
(define-constant ERROR-LOW-BALANCE (err u2002))
(define-constant ERROR-STREAM-NOT-EXISTS (err u2003))
(define-constant ERROR-STREAM-EXISTS (err u2004))
(define-constant ERROR-INVALID-VALUE (err u2005))
(define-constant ERROR-INVALID-FREQUENCY (err u2006))
(define-constant ERROR-STREAM-NOT-READY (err u2007))
(define-constant ERROR-STREAM-TERMINATED (err u2008))
(define-constant ERROR-INVALID-RECEIVER (err u2009))

;; Protocol administrator
(define-constant PROTOCOL-ADMIN tx-sender)

;; Stream state definitions
(define-constant STATE-FLOWING u1)
(define-constant STATE-FROZEN u2)
(define-constant STATE-TERMINATED u3)

;; Minimum frequency (1 day in blocks)
(define-constant MIN-FREQUENCY u144)

;; Core data maps
(define-map streams
  { stream-id: uint }
  {
    sender: principal,
    receiver: principal,
    value: uint,
    frequency: uint,
    next-release: uint,
    state: uint,
    total-streamed: uint,
    release-count: uint,
    initiated-at: uint
  }
)

;; User stream tracking
(define-map user-streams
  { user: principal }
  { stream-ids: (list 100 uint) }
)

;; Stream identifier counter
(define-data-var stream-counter uint u0)

;; Protocol commission (basis points)
(define-data-var protocol-commission uint u50)

;; Protocol treasury
(define-data-var protocol-treasury uint u0)

;; Event loggers
(define-private (log-stream-initiated (id uint) (sender principal) (receiver principal) (value uint))
  (print {
    event: "stream-initiated",
    stream-id: id,
    sender: sender,
    receiver: receiver,
    value: value,
    block-height: block-height
  })
)

(define-private (log-stream-released (id uint) (value uint))
  (print {
    event: "stream-released",
    stream-id: id,
    value: value,
    block-height: block-height
  })
)

;; Read-only functions
(define-read-only (get-stream (stream-id uint))
  (map-get? streams { stream-id: stream-id })
)

(define-read-only (get-user-streams (user principal))
  (default-to { stream-ids: (list) } (map-get? user-streams { user: user }))
)

(define-read-only (get-stream-counter)
  (var-get stream-counter)
)

(define-read-only (get-protocol-commission)
  (var-get protocol-commission)
)

(define-read-only (get-protocol-treasury)
  (var-get protocol-treasury)
)

(define-read-only (is-stream-ready (stream-id uint))
  (match (map-get? streams { stream-id: stream-id })
    stream-data
    (and
      (is-eq (get state stream-data) STATE-FLOWING)
      (>= block-height (get next-release stream-data))
    )
    false
  )
)

;; Helper functions
(define-private (compute-commission (value uint))
  (/ (* value (var-get protocol-commission)) u10000)
)

(define-private (register-user-stream (user principal) (stream-id uint))
  (let
    (
      (existing-streams (get stream-ids (get-user-streams user)))
      (new-streams (unwrap-panic (as-max-len? (append existing-streams stream-id) u100)))
    )
    (map-set user-streams { user: user } { stream-ids: new-streams })
  )
)

;; Public interface

;; Initiate new stream
(define-public (initiate-stream (receiver principal) (value uint) (frequency uint))
  (let
    (
      (stream-id (+ (var-get stream-counter) u1))
      (commission (compute-commission value))
      (total-value (+ value commission))
    )
    ;; Input validation
    (asserts! (> value u0) ERROR-INVALID-VALUE)
    (asserts! (>= frequency MIN-FREQUENCY) ERROR-INVALID-FREQUENCY)
    (asserts! (not (is-eq receiver tx-sender)) ERROR-INVALID-RECEIVER)
    (asserts! (>= (stx-get-balance tx-sender) total-value) ERROR-LOW-BALANCE)
    
    ;; Initial transfer
    (try! (stx-transfer? total-value tx-sender (as-contract tx-sender)))
    
    ;; Release to receiver
    (try! (as-contract (stx-transfer? value tx-sender receiver)))
    
    ;; Update treasury
    (var-set protocol-treasury (+ (var-get protocol-treasury) commission))
    
    ;; Create stream record
    (map-set streams
      { stream-id: stream-id }
      {
        sender: tx-sender,
        receiver: receiver,
        value: value,
        frequency: frequency,
        next-release: (+ block-height frequency),
        state: STATE-FLOWING,
        total-streamed: value,
        release-count: u1,
        initiated-at: block-height
      }
    )
    
    ;; Register stream
    (register-user-stream tx-sender stream-id)
    
    ;; Increment counter
    (var-set stream-counter stream-id)
    
    ;; Log event
    (log-stream-initiated stream-id tx-sender receiver value)
    
    (ok stream-id)
  )
)

;; Release stream payment
(define-public (release-stream (stream-id uint))
  (let
    (
      (stream-data (unwrap! (map-get? streams { stream-id: stream-id }) ERROR-STREAM-NOT-EXISTS))
      (sender (get sender stream-data))
      (receiver (get receiver stream-data))
      (value (get value stream-data))
      (frequency (get frequency stream-data))
      (commission (compute-commission value))
      (total-value (+ value commission))
    )
    ;; Validation checks
    (asserts! (is-eq (get state stream-data) STATE-FLOWING) ERROR-STREAM-TERMINATED)
    (asserts! (>= block-height (get next-release stream-data)) ERROR-STREAM-NOT-READY)
    (asserts! (>= (stx-get-balance sender) total-value) ERROR-LOW-BALANCE)
    
    ;; Transfer from sender
    (try! (stx-transfer? total-value sender (as-contract tx-sender)))
    
    ;; Release to receiver
    (try! (as-contract (stx-transfer? value tx-sender receiver)))
    
    ;; Update treasury
    (var-set protocol-treasury (+ (var-get protocol-treasury) commission))
    
    ;; Update stream record
    (map-set streams
      { stream-id: stream-id }
      (merge stream-data
        {
          next-release: (+ block-height frequency),
          total-streamed: (+ (get total-streamed stream-data) value),
          release-count: (+ (get release-count stream-data) u1)
        }
      )
    )
    
    ;; Log event
    (log-stream-released stream-id value)
    
    (ok true)
  )
)

;; Terminate stream
(define-public (terminate-stream (stream-id uint))
  (let
    (
      (stream-data (unwrap! (map-get? streams { stream-id: stream-id }) ERROR-STREAM-NOT-EXISTS))
    )
    (asserts! (is-eq tx-sender (get sender stream-data)) ERROR-NOT-AUTHORIZED)
    (asserts! (not (is-eq (get state stream-data) STATE-TERMINATED)) ERROR-STREAM-TERMINATED)
    
    (map-set streams
      { stream-id: stream-id }
      (merge stream-data { state: STATE-TERMINATED })
    )
    
    (ok true)
  )
)

;; Freeze stream
(define-public (freeze-stream (stream-id uint))
  (let
    (
      (stream-data (unwrap! (map-get? streams { stream-id: stream-id }) ERROR-STREAM-NOT-EXISTS))
    )
    (asserts! (is-eq tx-sender (get sender stream-data)) ERROR-NOT-AUTHORIZED)
    (asserts! (is-eq (get state stream-data) STATE-FLOWING) ERROR-STREAM-TERMINATED)
    
    (map-set streams
      { stream-id: stream-id }
      (merge stream-data { state: STATE-FROZEN })
    )
    
    (ok true)
  )
)

;; Unfreeze stream
(define-public (unfreeze-stream (stream-id uint))
  (let
    (
      (stream-data (unwrap! (map-get? streams { stream-id: stream-id }) ERROR-STREAM-NOT-EXISTS))
      (frequency (get frequency stream-data))
    )
    (asserts! (is-eq tx-sender (get sender stream-data)) ERROR-NOT-AUTHORIZED)
    (asserts! (is-eq (get state stream-data) STATE-FROZEN) ERROR-STREAM-NOT-EXISTS)
    
    (map-set streams
      { stream-id: stream-id }
      (merge stream-data 
        { 
          state: STATE-FLOWING,
          next-release: (+ block-height frequency)
        }
      )
    )
    
    (ok true)
  )
)

;; Admin operations

;; Update protocol commission
(define-public (set-protocol-commission (new-commission uint))
  (begin
    (asserts! (is-eq tx-sender PROTOCOL-ADMIN) ERROR-NOT-AUTHORIZED)
    (asserts! (<= new-commission u1000) ERROR-INVALID-VALUE)
    (var-set protocol-commission new-commission)
    (ok true)
  )
)

;; Withdraw from treasury
(define-public (withdraw-treasury (value uint))
  (begin
    (asserts! (is-eq tx-sender PROTOCOL-ADMIN) ERROR-NOT-AUTHORIZED)
    (asserts! (<= value (var-get protocol-treasury)) ERROR-LOW-BALANCE)
    
    (try! (as-contract (stx-transfer? value tx-sender PROTOCOL-ADMIN)))
    (var-set protocol-treasury (- (var-get protocol-treasury) value))
    
    (ok true)
  )
)

;; Bulk stream releases
(define-public (bulk-release-streams (stream-ids (list 20 uint)))
  (let
    (
      (results (map release-stream stream-ids))
    )
    (ok results)
  )
)