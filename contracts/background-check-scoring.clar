(define-constant ERR_INVALID_SCORE (err u200))
(define-constant ERR_SCORING_UNAUTHORIZED (err u201))
(define-constant ERR_CHECK_NOT_FOUND (err u202))

(define-map check-scores
  uint
  {
    base-score: uint,
    risk-multiplier: uint,
    final-score: uint,
    risk-category: (string-ascii 10),
    calculated-at: uint
  }
)

(define-map scoring-weights
  (string-ascii 50)
  {
    base-weight: uint,
    risk-factor: uint,
    max-score: uint
  }
)

(define-map employer-score-stats
  principal
  {
    total-scored-checks: uint,
    average-score: uint,
    high-risk-count: uint,
    low-risk-count: uint
  }
)

(define-data-var scoring-enabled bool true)

(define-read-only (get-check-score (check-id uint))
  (map-get? check-scores check-id)
)

(define-read-only (get-scoring-weight (check-type (string-ascii 50)))
  (map-get? scoring-weights check-type)
)

(define-read-only (get-employer-stats (employer principal))
  (map-get? employer-score-stats employer)
)

(define-public (configure-scoring-weight 
  (check-type (string-ascii 50))
  (base-weight uint)
  (risk-factor uint)
  (max-score uint)
)
  (begin
    (asserts! (var-get scoring-enabled) ERR_SCORING_UNAUTHORIZED)
    (asserts! (and (>= base-weight u1) (<= base-weight u100)) ERR_INVALID_SCORE)
    (asserts! (and (>= risk-factor u1) (<= risk-factor u10)) ERR_INVALID_SCORE)
    (asserts! (and (>= max-score u50) (<= max-score u1000)) ERR_INVALID_SCORE)
    
    (map-set scoring-weights check-type {
      base-weight: base-weight,
      risk-factor: risk-factor,
      max-score: max-score
    })
    (ok true)
  )
)

(define-public (calculate-background-check-score (check-id uint))
  (let (
    (check-info (unwrap! (contract-call? .Blockchain-Logged-Background-Checks get-background-check check-id) ERR_CHECK_NOT_FOUND))
    (check-type (get check-type check-info))
    (status (get status check-info))
    (weights (unwrap! (map-get? scoring-weights check-type) ERR_INVALID_SCORE))
    (base-score (calculate-base-score status (get base-weight weights)))
    (risk-multiplier (calculate-risk-multiplier (get expiry-date check-info) (get risk-factor weights)))
    (final-score (/ (* base-score risk-multiplier) u100))
    (risk-cat (determine-risk-category final-score (get max-score weights)))
  )
    (begin
      (map-set check-scores check-id {
        base-score: base-score,
        risk-multiplier: risk-multiplier,
        final-score: final-score,
        risk-category: risk-cat,
        calculated-at: stacks-block-height
      })
      (update-employer-statistics (get employer check-info) final-score risk-cat)
      (ok final-score)
    )
  )
)

(define-private (calculate-base-score (status (string-ascii 20)) (weight uint))
  (if (is-eq status "passed")
    (* weight u10)
    (if (is-eq status "failed")
      (* weight u2)
      (* weight u5)
    )
  )
)

(define-private (calculate-risk-multiplier (expiry-date uint) (risk-factor uint))
  (let (
    (current-block stacks-block-height)
    (time-factor (if (> expiry-date current-block) 
                    (+ u80 (/ (* (- expiry-date current-block) u20) u1000))
                    u60))
  )
    (+ u50 (/ (* time-factor risk-factor) u10))
  )
)

(define-private (determine-risk-category (score uint) (max-score uint))
  (let ((threshold-high (/ (* max-score u70) u100))
        (threshold-low (/ (* max-score u30) u100)))
    (if (>= score threshold-high)
      "low"
      (if (<= score threshold-low)
        "high"
        "medium"
      )
    )
  )
)

(define-private (update-employer-statistics (employer principal) (score uint) (risk-category (string-ascii 10)))
  (let (
    (current-stats (default-to {total-scored-checks: u0, average-score: u0, high-risk-count: u0, low-risk-count: u0}
                                (map-get? employer-score-stats employer)))
    (new-total (+ (get total-scored-checks current-stats) u1))
    (new-avg (/ (+ (* (get average-score current-stats) (get total-scored-checks current-stats)) score) new-total))
    (new-high (if (is-eq risk-category "high") (+ (get high-risk-count current-stats) u1) (get high-risk-count current-stats)))
    (new-low (if (is-eq risk-category "low") (+ (get low-risk-count current-stats) u1) (get low-risk-count current-stats)))
  )
    (begin
      (map-set employer-score-stats employer {
        total-scored-checks: new-total,
        average-score: new-avg,
        high-risk-count: new-high,
        low-risk-count: new-low
      })
      true
    )
  )
)