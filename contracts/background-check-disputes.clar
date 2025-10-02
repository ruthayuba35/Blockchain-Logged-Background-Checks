(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_DISPUTE_NOT_FOUND (err u400))
(define-constant ERR_INVALID_DISPUTE_STATE (err u401))
(define-constant ERR_INSUFFICIENT_STAKE (err u402))
(define-constant ERR_DISPUTE_EXPIRED (err u403))
(define-constant ERR_UNAUTHORIZED_RESOLVER (err u404))
(define-constant ERR_ALREADY_DISPUTED (err u405))

(define-constant DISPUTE_WINDOW u1440)
(define-constant MIN_STAKE_AMOUNT u1000000)

(define-data-var dispute-counter uint u1)

(define-map disputes
  uint
  {
    check-id: uint,
    challenger: principal,
    defender: principal,
    stake-amount: uint,
    dispute-reason: (string-ascii 200),
    state: (string-ascii 10),
    created-at: uint,
    resolution-deadline: uint,
    challenger-staked: bool,
    defender-staked: bool
  }
)

(define-map dispute-evidence
  uint
  {
    challenger-hash: (buff 32),
    defender-hash: (buff 32),
    evidence-count: uint
  }
)

(define-map active-disputes
  uint
  uint
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes dispute-id)
)

(define-read-only (get-dispute-evidence (dispute-id uint))
  (map-get? dispute-evidence dispute-id)
)

(define-read-only (check-dispute-status (check-id uint))
  (map-get? active-disputes check-id)
)

(define-public (initiate-dispute (check-id uint) (reason (string-ascii 200)))
  (let (
    (dispute-id (var-get dispute-counter))
    (check-info (unwrap! (contract-call? .Blockchain-Logged-Background-Checks get-background-check check-id) ERR_DISPUTE_NOT_FOUND))
    (employer (get employer check-info))
  )
    (asserts! (is-none (map-get? active-disputes check-id)) ERR_ALREADY_DISPUTED)
    (try! (stx-transfer? MIN_STAKE_AMOUNT tx-sender (as-contract tx-sender)))
    
    (map-set disputes dispute-id {
      check-id: check-id,
      challenger: tx-sender,
      defender: employer,
      stake-amount: MIN_STAKE_AMOUNT,
      dispute-reason: reason,
      state: "pending",
      created-at: stacks-block-height,
      resolution-deadline: (+ stacks-block-height DISPUTE_WINDOW),
      challenger-staked: true,
      defender-staked: false
    })
    
    (map-set active-disputes check-id dispute-id)
    (var-set dispute-counter (+ dispute-id u1))
    (ok dispute-id)
  )
)

(define-public (defend-dispute (dispute-id uint))
  (let ((dispute (unwrap! (map-get? disputes dispute-id) ERR_DISPUTE_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get defender dispute)) ERR_UNAUTHORIZED_RESOLVER)
    (asserts! (is-eq (get state dispute) "pending") ERR_INVALID_DISPUTE_STATE)
    (asserts! (not (get defender-staked dispute)) ERR_INVALID_DISPUTE_STATE)
    
    (try! (stx-transfer? MIN_STAKE_AMOUNT tx-sender (as-contract tx-sender)))
    (map-set disputes dispute-id (merge dispute {defender-staked: true, state: "active"}))
    (ok true)
  )
)

(define-public (submit-evidence (dispute-id uint) (evidence-hash (buff 32)))
  (let ((dispute (unwrap! (map-get? disputes dispute-id) ERR_DISPUTE_NOT_FOUND)))
    (asserts! (is-eq (get state dispute) "active") ERR_INVALID_DISPUTE_STATE)
    (asserts! (< stacks-block-height (get resolution-deadline dispute)) ERR_DISPUTE_EXPIRED)
    
    (ok (update-evidence dispute-id evidence-hash tx-sender (get challenger dispute) (get defender dispute)))
  )
)

(define-public (resolve-dispute (dispute-id uint) (outcome (string-ascii 10)))
  (let ((dispute (unwrap! (map-get? disputes dispute-id) ERR_DISPUTE_NOT_FOUND)))
    (asserts! (>= stacks-block-height (get resolution-deadline dispute)) ERR_INVALID_DISPUTE_STATE)
    (asserts! (is-eq (get state dispute) "active") ERR_INVALID_DISPUTE_STATE)
    
    (try! (distribute-stakes dispute outcome))
    (map-set disputes dispute-id (merge dispute {state: "resolved"}))
    (map-delete active-disputes (get check-id dispute))
    (ok true)
  )
)

(define-private (update-evidence 
  (dispute-id uint) 
  (hash (buff 32)) 
  (submitter principal) 
  (challenger principal) 
  (defender principal)
)
  (let (
    (current (default-to {challenger-hash: 0x00, defender-hash: 0x00, evidence-count: u0} 
                         (map-get? dispute-evidence dispute-id)))
    (is-challenger (is-eq submitter challenger))
    (new-evidence (if is-challenger
                     (merge current {challenger-hash: hash, evidence-count: (+ (get evidence-count current) u1)})
                     (merge current {defender-hash: hash, evidence-count: (+ (get evidence-count current) u1)})))
  )
    (map-set dispute-evidence dispute-id new-evidence)
    true
  )
)

(define-private (distribute-stakes (dispute {
  check-id: uint,
  challenger: principal,
  defender: principal,
  stake-amount: uint,
  dispute-reason: (string-ascii 200),
  state: (string-ascii 10),
  created-at: uint,
  resolution-deadline: uint,
  challenger-staked: bool,
  defender-staked: bool
}) (outcome (string-ascii 10)))
  (let ((total-stake (* (get stake-amount dispute) u2)))
    (if (is-eq outcome "challenger")
      (as-contract (stx-transfer? total-stake tx-sender (get challenger dispute)))
      (if (is-eq outcome "defender")
        (as-contract (stx-transfer? total-stake tx-sender (get defender dispute)))
        (begin
          (try! (as-contract (stx-transfer? (get stake-amount dispute) tx-sender (get challenger dispute))))
          (as-contract (stx-transfer? (get stake-amount dispute) tx-sender (get defender dispute)))
        )
      )
    )
  )
)
