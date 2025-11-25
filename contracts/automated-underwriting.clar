;; Automated Underwriting System
;; Risk assessment and approval automation for lending

(define-constant system-admin tx-sender)
(define-constant err-admin-required (err u300))
(define-constant err-system-offline (err u301))
(define-constant err-system-running (err u302))
(define-constant err-invalid-profile (err u303))
(define-constant err-balance-low (err u304))
(define-constant err-not-applicant (err u305))
(define-constant err-invalid-application (err u306))
(define-constant err-missing-criteria (err u307))
(define-constant err-zero-amount (err u308))
(define-constant err-risk-exceeds (err u309))
(define-constant err-bad-reference (err u310))
(define-constant err-disbursement-failed (err u311))
(define-constant err-not-underwriter (err u312))
(define-constant err-role-violation (err u313))
(define-constant err-invalid-record (err u314))
(define-constant err-deadline-passed (err u315))

(define-data-var system-enabled bool false)
(define-data-var profile-index uint u0)
(define-data-var application-index uint u0)
(define-data-var activity-index uint u0)

(define-map risk-profiles
  { profile-id: uint }
  {
    profile-label: (string-ascii 50),
    available-funds: uint,
    base-loan-size: uint,
    max-loan-amount: uint,
    approved-borrowers: (list 200 principal),
    lead-underwriter: principal,
    review-window: uint,
    initialized-at: uint
  }
)

(define-map loan-applications
  { application-id: uint }
  {
    profile-id: uint,
    applicant: principal,
    requested-amount: uint,
    decision: (string-ascii 20),
    applied-at: uint
  }
)

(define-map activity-records
  { record-id: uint }
  {
    event-type: (string-ascii 20),
    profile-id: (optional uint),
    application-id: (optional uint),
    participant: (optional principal),
    value: (optional uint)
  }
)

(define-private (record-activity (event-type (string-ascii 20)) (profile-id (optional uint)) (application-id (optional uint)) (participant (optional principal)) (value (optional uint)))
  (let ((record-id (+ (var-get activity-index) u1)))
    (var-set activity-index record-id)
    (map-set activity-records { record-id: record-id } 
      { event-type: event-type, profile-id: profile-id, application-id: application-id, participant: participant, value: value })
    record-id
  )
)

(define-public (enable-system)
  (begin
    (asserts! (is-eq tx-sender system-admin) err-admin-required)
    (asserts! (not (var-get system-enabled)) err-system-running)
    (var-set system-enabled true)
    (record-activity "system-start" none none none none)
    (ok true)
  )
)

(define-public (establish-profile (profile-label (string-ascii 50)) (base-loan-size uint) (max-loan-amount uint) (lead-underwriter principal) (review-window uint))
  (begin
    (asserts! (var-get system-enabled) err-system-offline)
    (asserts! (> (len profile-label) u0) err-missing-criteria)
    (asserts! (> base-loan-size u0) err-zero-amount)
    (asserts! (> max-loan-amount base-loan-size) err-risk-exceeds)
    (asserts! (not (is-eq lead-underwriter tx-sender)) err-role-violation)
    (asserts! (> review-window u0) err-deadline-passed)
    (let ((profile-id (+ (var-get profile-index) u1)) (initialized-at block-height))
      (map-set risk-profiles { profile-id: profile-id } 
        { profile-label: profile-label, available-funds: u0, base-loan-size: base-loan-size, 
          max-loan-amount: max-loan-amount, approved-borrowers: (list), lead-underwriter: lead-underwriter, 
          review-window: review-window, initialized-at: initialized-at })
      (var-set profile-index profile-id)
      (record-activity "new-profile" (some profile-id) none (some lead-underwriter) none)
      (ok profile-id)
    )
  )
)

(define-public (deposit-collateral (profile-id uint))
  (begin
    (asserts! (var-get system-enabled) err-system-offline)
    (asserts! (> profile-id u0) err-bad-reference)
    (asserts! (<= profile-id (var-get profile-index)) err-invalid-profile)
    (let ((profile (unwrap! (map-get? risk-profiles { profile-id: profile-id }) err-invalid-profile)))
      (asserts! (is-eq (stx-transfer? (get base-loan-size profile) tx-sender (as-contract tx-sender)) (ok true)) err-balance-low)
      (record-activity "deposit" (some profile-id) none (some tx-sender) none)
      (ok true)
    )
  )
)

(define-public (approve-borrower (profile-id uint) (borrower principal))
  (begin
    (asserts! (var-get system-enabled) err-system-offline)
    (asserts! (> profile-id u0) err-bad-reference)
    (asserts! (<= profile-id (var-get profile-index)) err-invalid-profile)
    (let ((profile (unwrap! (map-get? risk-profiles { profile-id: profile-id }) err-invalid-profile)))
      (asserts! (is-eq tx-sender (get lead-underwriter profile)) err-not-underwriter)
      (asserts! (not (is-eq borrower tx-sender)) err-role-violation)
      (map-set risk-profiles { profile-id: profile-id } 
        (merge profile { available-funds: (+ (get available-funds profile) (get base-loan-size profile)), 
                        approved-borrowers: (unwrap! (as-max-len? (append (get approved-borrowers profile) borrower) u200) err-invalid-profile) }))
      (record-activity "approved" (some profile-id) none (some borrower) none)
      (ok true)
    )
  )
)

(define-public (file-application (profile-id uint) (requested-amount uint))
  (begin
    (asserts! (var-get system-enabled) err-system-offline)
    (asserts! (> profile-id u0) err-bad-reference)
    (asserts! (<= profile-id (var-get profile-index)) err-invalid-profile)
    (asserts! (> requested-amount u0) err-disbursement-failed)
    (let ((profile (unwrap! (map-get? risk-profiles { profile-id: profile-id }) err-invalid-profile)) 
          (application-id (+ (var-get application-index) u1)))
      (asserts! (is-some (index-of (get approved-borrowers profile) tx-sender)) err-not-applicant)
      (asserts! (<= requested-amount (get max-loan-amount profile)) err-balance-low)
      (asserts! (<= block-height (+ (get initialized-at profile) (get review-window profile))) err-deadline-passed)
      (map-set loan-applications { application-id: application-id } 
        { profile-id: profile-id, applicant: tx-sender, requested-amount: requested-amount, 
          decision: "reviewing", applied-at: block-height })
      (var-set application-index application-id)
      (record-activity "application" (some profile-id) (some application-id) (some tx-sender) (some requested-amount))
      (ok application-id)
    )
  )
)

(define-public (render-decision (application-id uint) (grant bool))
  (begin
    (asserts! (var-get system-enabled) err-system-offline)
    (asserts! (> application-id u0) err-bad-reference)
    (asserts! (<= application-id (var-get application-index)) err-invalid-application)
    (let ((application (unwrap! (map-get? loan-applications { application-id: application-id }) err-invalid-application)) 
          (profile (unwrap! (map-get? risk-profiles { profile-id: (get profile-id application) }) err-invalid-profile)))
      (asserts! (is-eq tx-sender (get lead-underwriter profile)) err-not-underwriter)
      (asserts! (<= block-height (+ (get applied-at application) (get review-window profile))) err-deadline-passed)
      (if grant
        (begin
          (asserts! (>= (get available-funds profile) (get requested-amount application)) err-balance-low)
          (map-set risk-profiles { profile-id: (get profile-id application) } 
            (merge profile { available-funds: (- (get available-funds profile) (get requested-amount application)) }))
          (unwrap! (as-contract (stx-transfer? (get requested-amount application) tx-sender (get applicant application))) err-balance-low)
          (map-set loan-applications { application-id: application-id } (merge application { decision: "granted" }))
          (record-activity "granted" (some (get profile-id application)) (some application-id) (some (get applicant application)) (some (get requested-amount application)))
        )
        (begin
          (map-set loan-applications { application-id: application-id } (merge application { decision: "denied" }))
          (record-activity "denied" (some (get profile-id application)) (some application-id) (some (get applicant application)) none)
        )
      )
      (ok true)
    )
  )
)

(define-public (reassign-underwriter (profile-id uint) (new-underwriter principal))
  (begin
    (asserts! (var-get system-enabled) err-system-offline)
    (asserts! (> profile-id u0) err-bad-reference)
    (asserts! (<= profile-id (var-get profile-index)) err-invalid-profile)
    (asserts! (not (is-eq new-underwriter tx-sender)) err-role-violation)
    (let ((profile (unwrap! (map-get? risk-profiles { profile-id: profile-id }) err-invalid-profile)))
      (asserts! (is-eq tx-sender (get lead-underwriter profile)) err-not-underwriter)
      (map-set risk-profiles { profile-id: profile-id } (merge profile { lead-underwriter: new-underwriter }))
      (record-activity "reassign" (some profile-id) none (some new-underwriter) none)
      (ok true)
    )
  )
)

(define-read-only (query-profile (profile-id uint))
  (ok (unwrap! (map-get? risk-profiles { profile-id: profile-id }) err-invalid-profile))
)

(define-read-only (query-application (application-id uint))
  (ok (unwrap! (map-get? loan-applications { application-id: application-id }) err-invalid-application))
)

(define-read-only (query-record (record-id uint))
  (ok (unwrap! (map-get? activity-records { record-id: record-id }) err-invalid-record))
)

(define-read-only (total-records)
  (ok (var-get activity-index))
)