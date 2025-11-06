(define-constant ERR_DELEGATION_NOT_FOUND (err u500))
(define-constant ERR_DELEGATION_EXPIRED (err u501))
(define-constant ERR_UNAUTHORIZED_ACCESS (err u502))
(define-constant ERR_DELEGATION_EXISTS (err u503))
(define-constant ERR_INVALID_DURATION (err u504))

(define-constant MAX_DELEGATION_DURATION u52560)

(define-data-var delegation-counter uint u1)

(define-map delegations
  uint
  {
    grantor: principal,
    grantee: principal,
    check-id: uint,
    purpose: (string-ascii 100),
    granted-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

(define-map check-delegations
  uint
  (list 30 uint)
)

(define-map grantee-delegations
  principal
  (list 30 uint)
)

(define-read-only (get-delegation (delegation-id uint))
  (map-get? delegations delegation-id)
)

(define-read-only (get-check-delegations (check-id uint))
  (default-to (list) (map-get? check-delegations check-id))
)

(define-read-only (get-grantee-delegations (grantee principal))
  (default-to (list) (map-get? grantee-delegations grantee))
)

(define-read-only (has-valid-delegation (check-id uint) (grantee principal))
  (let ((delegations-list (get-check-delegations check-id)))
    (is-some (get found (fold find-valid-delegation delegations-list {target: grantee, found: none})))
  )
)

(define-public (grant-delegation
  (grantee principal)
  (check-id uint)
  (purpose (string-ascii 100))
  (duration uint)
)
  (let (
    (delegation-id (var-get delegation-counter))
    (check-info (unwrap! (contract-call? .Blockchain-Logged-Background-Checks get-background-check check-id) ERR_DELEGATION_NOT_FOUND))
    (current-delegations (get-check-delegations check-id))
    (grantee-list (get-grantee-delegations grantee))
  )
    (asserts! (and (> duration u0) (<= duration MAX_DELEGATION_DURATION)) ERR_INVALID_DURATION)
    
    (map-set delegations delegation-id {
      grantor: tx-sender,
      grantee: grantee,
      check-id: check-id,
      purpose: purpose,
      granted-at: stacks-block-height,
      expires-at: (+ stacks-block-height duration),
      is-active: true
    })
    
    (map-set check-delegations check-id 
      (unwrap-panic (as-max-len? (append current-delegations delegation-id) u30)))
    (map-set grantee-delegations grantee
      (unwrap-panic (as-max-len? (append grantee-list delegation-id) u30)))
    
    (var-set delegation-counter (+ delegation-id u1))
    (ok delegation-id)
  )
)

(define-public (revoke-delegation (delegation-id uint))
  (let ((delegation (unwrap! (map-get? delegations delegation-id) ERR_DELEGATION_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get grantor delegation)) ERR_UNAUTHORIZED_ACCESS)
    (asserts! (get is-active delegation) ERR_DELEGATION_NOT_FOUND)
    
    (map-set delegations delegation-id (merge delegation {is-active: false}))
    (ok true)
  )
)

(define-public (verify-delegation-access (check-id uint))
  (let (
    (delegations-list (get-check-delegations check-id))
    (result (fold find-valid-delegation delegations-list {target: tx-sender, found: none}))
  )
    (match (get found result)
      found-id (ok found-id)
      ERR_UNAUTHORIZED_ACCESS
    )
  )
)

(define-private (find-valid-delegation 
  (delegation-id uint) 
  (acc {target: principal, found: (optional uint)})
)
  (if (is-some (get found acc))
    acc
    (match (map-get? delegations delegation-id)
      delegation (if (and 
                      (is-eq (get grantee delegation) (get target acc))
                      (get is-active delegation)
                      (< stacks-block-height (get expires-at delegation)))
                    {target: (get target acc), found: (some delegation-id)}
                    acc)
      acc
    )
  )
)
