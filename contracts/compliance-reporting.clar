;; Compliance Reporting Contract
;; Handles REIT regulatory compliance and reporting requirements

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-REPORT-NOT-FOUND (err u501))
(define-constant ERR-INVALID-INPUT (err u502))
(define-constant ERR-COMPLIANCE-VIOLATION (err u503))

;; Data Variables
(define-data-var next-report-id uint u1)
(define-data-var current-tax-year uint u2024)
(define-data-var reit-qualification-status bool true)

;; Data Maps
(define-map compliance-reports
  { report-id: uint }
  {
    report-type: (string-ascii 50),
    tax-year: uint,
    filing-date: uint,
    due-date: uint,
    total-income: uint,
    distributed-income: uint,
    distribution-percentage: uint,
    asset-count: uint,
    investor-count: uint,
    status: (string-ascii 20),
    is-filed: bool
  }
)

(define-map reit-requirements
  { requirement-type: (string-ascii 50) }
  {
    current-value: uint,
    required-value: uint,
    is-compliant: bool,
    last-checked: uint
  }
)

(define-map audit-trail
  { audit-id: uint }
  {
    action: (string-ascii 100),
    timestamp: uint,
    user: principal,
    details: (string-ascii 500)
  }
)

;; Data Variables for audit trail
(define-data-var next-audit-id uint u1)

;; Read-only functions
(define-read-only (get-compliance-report (report-id uint))
  (map-get? compliance-reports { report-id: report-id })
)

(define-read-only (get-reit-requirement (requirement-type (string-ascii 50)))
  (map-get? reit-requirements { requirement-type: requirement-type })
)

(define-read-only (get-reit-qualification-status)
  (var-get reit-qualification-status)
)

(define-read-only (get-current-tax-year)
  (var-get current-tax-year)
)

(define-read-only (get-audit-entry (audit-id uint))
  (map-get? audit-trail { audit-id: audit-id })
)

;; Private functions
(define-private (is-authorized (caller principal))
  (is-eq caller CONTRACT-OWNER)
)

(define-private (log-audit-entry (action (string-ascii 100)) (details (string-ascii 500)))
  (let ((audit-id (var-get next-audit-id)))
    (map-set audit-trail
      { audit-id: audit-id }
      {
        action: action,
        timestamp: block-height,
        user: tx-sender,
        details: details
      }
    )
    (var-set next-audit-id (+ audit-id u1))
    audit-id
  )
)

;; Public functions
(define-public (create-compliance-report
  (report-type (string-ascii 50))
  (tax-year uint)
  (due-date uint)
  (total-income uint)
  (distributed-income uint)
  (asset-count uint)
  (investor-count uint))
  (let ((report-id (var-get next-report-id)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> total-income u0) ERR-INVALID-INPUT)
    ;; replaced HTML entity &lt;= with native Clarity <= operator
    (asserts! (<= distributed-income total-income) ERR-INVALID-INPUT)

    (let ((distribution-percentage (/ (* distributed-income u100) total-income)))
      (map-set compliance-reports
        { report-id: report-id }
        {
          report-type: report-type,
          tax-year: tax-year,
          filing-date: u0,
          due-date: due-date,
          total-income: total-income,
          distributed-income: distributed-income,
          distribution-percentage: distribution-percentage,
          asset-count: asset-count,
          investor-count: investor-count,
          status: "draft",
          is-filed: false
        }
      )

      (var-set next-report-id (+ report-id u1))
      (log-audit-entry "REPORT_CREATED" "New compliance report created")

      (ok report-id)
    )
  )
)

(define-public (file-compliance-report (report-id uint))
  (let ((report (unwrap! (map-get? compliance-reports { report-id: report-id }) ERR-REPORT-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-filed report)) ERR-INVALID-INPUT)

    ;; Check 90% distribution requirement
    (asserts! (>= (get distribution-percentage report) u90) ERR-COMPLIANCE-VIOLATION)

    (map-set compliance-reports
      { report-id: report-id }
      (merge report {
        filing-date: block-height,
        status: "filed",
        is-filed: true
      })
    )

    (log-audit-entry "REPORT_FILED" "Compliance report filed with regulators")

    (ok true)
  )
)

(define-public (update-reit-requirement
  (requirement-type (string-ascii 50))
  (current-value uint)
  (required-value uint))
  (let ((is-compliant (>= current-value required-value)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)

    (map-set reit-requirements
      { requirement-type: requirement-type }
      {
        current-value: current-value,
        required-value: required-value,
        is-compliant: is-compliant,
        last-checked: block-height
      }
    )

    ;; Update overall REIT qualification status
    (if (not is-compliant)
      (var-set reit-qualification-status false)
      true
    )

    (log-audit-entry "REQUIREMENT_UPDATED" requirement-type)

    (ok is-compliant)
  )
)

(define-public (check-distribution-compliance
  (total-income uint)
  (distributed-income uint))
  (let ((distribution-percentage (/ (* distributed-income u100) total-income)))
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)

    (let ((is-compliant (>= distribution-percentage u90)))
      (map-set reit-requirements
        { requirement-type: "income-distribution" }
        {
          current-value: distribution-percentage,
          required-value: u90,
          is-compliant: is-compliant,
          last-checked: block-height
        }
      )

      (if (not is-compliant)
        (var-set reit-qualification-status false)
        true
      )

      (log-audit-entry "DISTRIBUTION_COMPLIANCE_CHECK" "Income distribution compliance verified")

      (ok is-compliant)
    )
  )
)

(define-public (set-tax-year (new-tax-year uint))
  (begin
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> new-tax-year (var-get current-tax-year)) ERR-INVALID-INPUT)

    (var-set current-tax-year new-tax-year)
    (log-audit-entry "TAX_YEAR_UPDATED" "Tax year updated for new reporting period")

    (ok true)
  )
)

(define-public (restore-reit-qualification)
  (begin
    (asserts! (is-authorized tx-sender) ERR-NOT-AUTHORIZED)

    (var-set reit-qualification-status true)
    (log-audit-entry "QUALIFICATION_RESTORED" "REIT qualification status restored")

    (ok true)
  )
)
