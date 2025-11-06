(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_AUDIT_NOT_FOUND (err u300))
(define-constant ERR_INVALID_OPERATION (err u301))
(define-constant ERR_UNAUTHORIZED_AUDITOR (err u302))
(define-constant INIT_HASH (hash160 0x00))

(define-data-var audit-counter uint u1)

(define-map audit-trail
  uint
  {
    check-id: uint,
    operation-type: (string-ascii 20),
    previous-hash: (buff 20),
    current-hash: (buff 20),
    executor: principal,
    timestamp: uint,
    data-fingerprint: (buff 20)
  }
)

(define-map check-audit-history
  uint
  (list 20 uint)
)

(define-map authorized-auditors
  principal
  bool
)

(define-read-only (get-audit-entry (audit-id uint))
  (map-get? audit-trail audit-id)
)

(define-read-only (get-check-audits (check-id uint))
  (default-to (list) (map-get? check-audit-history check-id))
)

(define-read-only (verify-audit-chain (check-id uint))
  (let ((audits (get-check-audits check-id)))
    (fold validate-hash-chain audits {valid: true, prev-hash: INIT_HASH})
  )
)

(define-read-only (calculate-data-hash (check-id uint) (operation (string-ascii 20)))
  (hash160 (unwrap-panic (to-consensus-buff? {id: check-id, op: operation})))
)

(define-public (authorize-auditor (auditor principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED_AUDITOR)
    (map-set authorized-auditors auditor true)
    (ok true)
  )
)

(define-public (record-audit-event 
  (check-id uint)
  (operation-type (string-ascii 20))
  (data-context (string-ascii 100))
)
  (let (
    (audit-id (var-get audit-counter))
    (current-audits (get-check-audits check-id))
    (prev-hash (get-previous-hash current-audits))
    (data-fp (hash160 (unwrap-panic (to-consensus-buff? {id: check-id, ctx: data-context}))))
    (current-hash (hash160 (concat prev-hash data-fp)))
  )
    (map-set audit-trail audit-id {
      check-id: check-id,
      operation-type: operation-type,
      previous-hash: prev-hash,
      current-hash: current-hash,
      executor: tx-sender,
      timestamp: stacks-block-height,
      data-fingerprint: data-fp
    })
    
    (map-set check-audit-history check-id 
      (unwrap-panic (as-max-len? (append current-audits audit-id) u20)))
    
    (var-set audit-counter (+ audit-id u1))
    (ok audit-id)
  )
)

(define-private (get-previous-hash (audits (list 20 uint)))
  (match (get-last-audit audits)
    last-audit (get current-hash (unwrap-panic (map-get? audit-trail last-audit)))
    INIT_HASH
  )
)

(define-private (get-last-audit (audits (list 20 uint)))
  (let ((len (len audits)))
    (if (> len u0)
      (some (unwrap-panic (element-at audits (- len u1))))
      none
    )
  )
)

(define-private (validate-hash-chain (audit-id uint) (acc {valid: bool, prev-hash: (buff 20)}))
  (match (map-get? audit-trail audit-id)
    audit-entry (let ((expected-prev (get prev-hash acc)))
      {
        valid: (and (get valid acc) (is-eq (get previous-hash audit-entry) expected-prev)),
        prev-hash: (get current-hash audit-entry)
      }
    )
    {valid: false, prev-hash: INIT_HASH}
  )
)
