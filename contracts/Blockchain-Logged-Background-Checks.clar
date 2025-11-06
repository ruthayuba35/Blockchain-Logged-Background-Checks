(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ALREADY_REGISTERED (err u101))
(define-constant ERR_NOT_REGISTERED (err u102))
(define-constant ERR_INVALID_STATUS (err u103))
(define-constant ERR_BACKGROUND_CHECK_NOT_FOUND (err u104))
(define-constant ERR_ALREADY_EXISTS (err u105))

(define-data-var next-check-id uint u1)

(define-map employers
  principal
  {
    name: (string-ascii 100),
    institution-type: (string-ascii 50),
    registration-block: uint,
    is-verified: bool
  }
)

(define-map background-checks
  uint
  {
    subject-name: (string-ascii 100),
    subject-id: (string-ascii 50),
    employer: principal,
    check-type: (string-ascii 50),
    status: (string-ascii 20),
    completion-date: uint,
    expiry-date: uint,
    details: (string-ascii 500),
    created-at: uint
  }
)

(define-map subject-checks
  (string-ascii 50)
  (list 50 uint)
) 

(define-read-only (get-employer (employer principal))
  (map-get? employers employer)
)

(define-read-only (get-background-check (check-id uint))
  (map-get? background-checks check-id)
)

(define-read-only (get-subject-checks (subject-id (string-ascii 50)))
  (default-to (list) (map-get? subject-checks subject-id))
)

(define-read-only (is-employer-verified (employer principal))
  (match (map-get? employers employer)
    employer-info (get is-verified employer-info)
    false
  )
)

(define-read-only (get-current-block-height)
  stacks-block-height
)

(define-public (register-employer (name (string-ascii 100)) (institution-type (string-ascii 50)))
  (let ((employer tx-sender))
    (asserts! (is-none (map-get? employers employer)) ERR_ALREADY_REGISTERED)
    (map-set employers employer {
      name: name,
      institution-type: institution-type,
      registration-block: stacks-block-height,
      is-verified: false
    })
    (ok true)
  )
)

(define-public (verify-employer (employer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (match (map-get? employers employer)
      employer-info (begin
        (map-set employers employer (merge employer-info {is-verified: true}))
        (ok true)
      )
      ERR_NOT_REGISTERED
    )
  )
)

(define-public (submit-background-check 
  (subject-name (string-ascii 100))
  (subject-id (string-ascii 50))
  (check-type (string-ascii 50))
  (status (string-ascii 20))
  (completion-date uint)
  (expiry-date uint)
  (details (string-ascii 500))
)
  (let (
    (employer tx-sender)
    (check-id (var-get next-check-id))
    (current-checks (get-subject-checks subject-id))
  )
    (asserts! (is-employer-verified employer) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq status "passed") (is-eq status "failed") (is-eq status "pending")) ERR_INVALID_STATUS)
    
    (map-set background-checks check-id {
      subject-name: subject-name,
      subject-id: subject-id,
      employer: employer,
      check-type: check-type,
      status: status,
      completion-date: completion-date,
      expiry-date: expiry-date,
      details: details,
      created-at: stacks-block-height
    })
    
    (map-set subject-checks subject-id (unwrap-panic (as-max-len? (append current-checks check-id) u50)))
    (var-set next-check-id (+ check-id u1))
    (ok check-id)
  )
)

(define-public (update-background-check-status (check-id uint) (new-status (string-ascii 20)))
  (let ((check-info (unwrap! (map-get? background-checks check-id) ERR_BACKGROUND_CHECK_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get employer check-info)) ERR_UNAUTHORIZED)
    (asserts! (or (is-eq new-status "passed") (is-eq new-status "failed") (is-eq new-status "pending")) ERR_INVALID_STATUS)
    
    (map-set background-checks check-id (merge check-info {status: new-status}))
    (ok true)
  )
)

(define-read-only (verify-background-check (check-id uint))
  (match (map-get? background-checks check-id)
    check-info (let (
      (employer-info (unwrap! (map-get? employers (get employer check-info)) ERR_NOT_REGISTERED))
      (is-expired (> stacks-block-height (get expiry-date check-info)))
    )
      (ok {
        check: check-info,
        employer: employer-info,
        is-expired: is-expired,
        current-block: stacks-block-height
      })
    )
    ERR_BACKGROUND_CHECK_NOT_FOUND
  )
)

(define-read-only (get-checks-by-employer (employer principal))
  (filter check-by-employer (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20))
)

(define-read-only (check-by-employer (check-id uint))
  (match (map-get? background-checks check-id)
    check-info (is-eq (get employer check-info) tx-sender)
    false
  )
)

(define-read-only (get-check-id-list (id uint))
  id
)

(define-read-only (get-total-checks)
  (- (var-get next-check-id) u1)
)

(define-read-only (is-check-expired (check-id uint))
  (match (map-get? background-checks check-id)
    check-info (> stacks-block-height (get expiry-date check-info))
    true
  )
)

(define-read-only (filter-check-status (check-id uint) (acc {result: (list 50 uint), target: (string-ascii 20)}))
  (let ((target-status (get target acc))
        (current-result (get result acc)))
    (if (check-has-status check-id target-status)
      (merge acc {result: (unwrap-panic (as-max-len? (append current-result check-id) u50))})
      acc)))

(define-read-only (get-checks-by-status (target-status (string-ascii 20)))
  (get result (fold filter-check-status (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20) 
                    {result: (list), target: target-status}))
)

(define-read-only (check-has-status (check-id uint) (target-status (string-ascii 20)))
  (match (map-get? background-checks check-id)
    check-info (is-eq (get status check-info) target-status)
    false
  )
)
