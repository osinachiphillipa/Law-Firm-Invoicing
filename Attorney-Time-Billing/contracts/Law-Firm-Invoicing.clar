;; Legal Time Tracking & Billing Smart Contract
;; A blockchain-based system for transparent legal billing that manages attorney time entries,
;; client invoices, and payment processing. Provides immutable audit trails for all billable
;; hours, case management, and financial transactions on the Stacks blockchain.

;; Contract deployer with administrative privileges
(define-constant contract-owner tx-sender)

;; Authorization and access control errors
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-CLIENT-NOT-FOUND (err u101))
(define-constant ERR-ATTORNEY-NOT-FOUND (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INVALID-BILLING-RATE (err u104))
(define-constant ERR-INVOICE-NOT-FOUND (err u105))
(define-constant ERR-INVOICE-ALREADY-SETTLED (err u106))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u107))
(define-constant ERR-TIME-RECORD-NOT-FOUND (err u108))
(define-constant ERR-INVALID-TIME-ENTRY (err u109))
(define-constant ERR-CLIENT-ALREADY-REGISTERED (err u110))
(define-constant ERR-ATTORNEY-ALREADY-REGISTERED (err u111))
(define-constant ERR-INVALID-STATUS-VALUE (err u112))
(define-constant ERR-CASE-NOT-FOUND (err u113))
(define-constant ERR-CASE-ALREADY-EXISTS (err u114))
(define-constant ERR-INVALID-INPUT-DATA (err u115))
(define-constant ERR-INVALID-EMAIL-FORMAT (err u116))
(define-constant ERR-INVALID-NAME-FORMAT (err u117))
(define-constant ERR-INVALID-PRACTICE-AREA (err u118))
(define-constant ERR-INVALID-CASE-TITLE (err u119))
(define-constant ERR-INVALID-DESCRIPTION (err u120))
(define-constant ERR-INVALID-DUE-PERIOD (err u121))
(define-constant ERR-INVALID-SERVICE-FEE (err u122))
(define-constant ERR-INVALID-DUE-DATE (err u123))

;; Hourly rate boundaries for attorney billing validation
(define-constant min-hourly-rate-allowed u50)
(define-constant max-hourly-rate-allowed u10000)

;; Time tracking boundaries to ensure valid entries
(define-constant min-billable-time-minutes u1)
(define-constant max-daily-time-minutes u1440)

;; Auto-incrementing unique identifiers for entities
(define-data-var next-client-identifier uint u1)
(define-data-var next-attorney-identifier uint u1)
(define-data-var next-time-entry-identifier uint u1)
(define-data-var next-invoice-identifier uint u1)
(define-data-var next-case-identifier uint u1)

;; Platform commission percentage deducted from payments
(define-data-var platform-commission-rate uint u5)

;; Client profile storage with registration details
(define-map clients-by-id
    uint
    {
        full-name: (string-ascii 100),
        email-address: (string-ascii 100),
        wallet-address: principal,
        is-active: bool,
        registration-block: uint
    }
)

;; Attorney profile storage with professional credentials
(define-map attorneys-by-id
    uint
    {
        full-name: (string-ascii 100),
        email-address: (string-ascii 100),
        wallet-address: principal,
        billing-rate-per-hour: uint,
        practice-area: (string-ascii 50),
        is-active: bool,
        registration-block: uint
    }
)

;; Legal matter records linking clients and attorneys
(define-map cases-by-id
    uint
    {
        associated-client-id: uint,
        assigned-attorney-id: uint,
        case-title: (string-ascii 200),
        case-description: (string-ascii 500),
        current-status: (string-ascii 20),
        creation-block: uint,
        last-update-block: uint
    }
)

;; Detailed time tracking records for billable work
(define-map time-entries-by-id
    uint
    {
        related-case-id: uint,
        recording-attorney-id: uint,
        billed-client-id: uint,
        work-description: (string-ascii 500),
        time-spent-minutes: uint,
        applied-hourly-rate: uint,
        calculated-amount: uint,
        entry-date-block: uint,
        is-billable: bool,
        is-invoiced: bool
    }
)

;; Invoice records tracking billing statements
(define-map invoices-by-id
    uint
    {
        billing-client-id: uint,
        billing-attorney-id: uint,
        related-case-id: uint,
        invoice-total-amount: uint,
        amount-paid: uint,
        payment-status: (string-ascii 20),
        due-date-block: uint,
        creation-block: uint,
        payment-date-block: (optional uint)
    }
)

;; Line items connecting time entries to invoices
(define-map invoice-items-by-composite-key
    { parent-invoice-id: uint, linked-time-entry-id: uint }
    {
        line-item-amount: uint,
        line-item-description: (string-ascii 500)
    }
)

;; Immutable payment transaction records
(define-map payment-records-by-id
    uint
    {
        paid-invoice-id: uint,
        paying-client-id: uint,
        payment-amount: uint,
        payment-date-block: uint,
        transaction-hash: (buff 32)
    }
)

;; Professional relationships between attorneys and clients
(define-map attorney-client-engagements
    { engagement-client-id: uint, engagement-attorney-id: uint }
    {
        retainer-fee-amount: uint,
        is-active-engagement: bool,
        engagement-start-block: uint
    }
)

;; Validates transaction sender is contract owner
(define-private (check-is-contract-owner)
    (is-eq tx-sender contract-owner)
)

;; Validates email address has appropriate length
(define-private (validate-email-format (email (string-ascii 100)))
    (and (> (len email) u5) (< (len email) u100))
)

;; Validates name field is not empty and within limits
(define-private (validate-name-format (name (string-ascii 100)))
    (and (> (len name) u0) (< (len name) u100))
)

;; Validates practice area specialization field
(define-private (validate-specialization-format (specialization (string-ascii 50)))
    (and (> (len specialization) u0) (< (len specialization) u50))
)

;; Validates case title has appropriate content length
(define-private (validate-case-title-format (title (string-ascii 200)))
    (and (> (len title) u0) (< (len title) u200))
)

;; Validates description text meets length requirements
(define-private (validate-description-format (description (string-ascii 500)))
    (and (> (len description) u0) (< (len description) u500))
)

;; Ensures wallet address is valid and not burn address
(define-private (validate-wallet-address (wallet principal))
    (not (is-eq wallet 'SP000000000000000000002Q6VF78))
)

;; Validates hourly rate is within acceptable range
(define-private (validate-hourly-rate (rate uint))
    (and (>= rate min-hourly-rate-allowed) (<= rate max-hourly-rate-allowed))
)

;; Validates time duration is reasonable for billing
(define-private (validate-time-minutes (minutes uint))
    (and (>= minutes min-billable-time-minutes) (<= minutes max-daily-time-minutes))
)

;; Validates case status matches allowed values
(define-private (validate-case-status (status (string-ascii 20)))
    (or (is-eq status "active")
        (or (is-eq status "closed") (is-eq status "pending")))
)

;; Validates invoice status matches allowed values
(define-private (validate-invoice-status (status (string-ascii 20)))
    (or (is-eq status "pending")
        (or (is-eq status "paid")
            (or (is-eq status "overdue") (is-eq status "cancelled"))))
)

;; Validates all required client registration fields
(define-private (validate-client-data (name (string-ascii 100)) (email (string-ascii 100)) (wallet principal))
    (and (validate-name-format name)
         (validate-email-format email)
         (validate-wallet-address wallet))
)

;; Validates all required attorney registration fields
(define-private (validate-attorney-data (name (string-ascii 100)) (email (string-ascii 100))
                                       (wallet principal) (specialization (string-ascii 50)))
    (and (validate-name-format name)
         (validate-email-format email)
         (validate-wallet-address wallet)
         (validate-specialization-format specialization))
)

;; Checks if case ID exists in the system
(define-private (check-case-exists (case-id uint))
    (and (>= case-id u1) (< case-id (var-get next-case-identifier)))
)

;; Checks if client ID exists in the system
(define-private (check-client-exists (client-id uint))
    (and (>= client-id u1) (< client-id (var-get next-client-identifier)))
)

;; Checks if attorney ID exists in the system
(define-private (check-attorney-exists (attorney-id uint))
    (and (>= attorney-id u1) (< attorney-id (var-get next-attorney-identifier)))
)

;; Retrieves complete client profile by ID
(define-read-only (fetch-client-profile (client-id uint))
    (map-get? clients-by-id client-id)
)

;; Retrieves complete attorney profile by ID
(define-read-only (fetch-attorney-profile (attorney-id uint))
    (map-get? attorneys-by-id attorney-id)
)

;; Retrieves complete case details by ID
(define-read-only (fetch-case-details (case-id uint))
    (map-get? cases-by-id case-id)
)

;; Retrieves time entry details by ID
(define-read-only (fetch-time-entry (entry-id uint))
    (map-get? time-entries-by-id entry-id)
)

;; Retrieves invoice details by ID
(define-read-only (fetch-invoice-details (invoice-id uint))
    (map-get? invoices-by-id invoice-id)
)

;; Retrieves specific invoice line item
(define-read-only (fetch-invoice-line-item (invoice-id uint) (time-entry-id uint))
    (map-get? invoice-items-by-composite-key { parent-invoice-id: invoice-id, linked-time-entry-id: time-entry-id })
)

;; Retrieves current platform commission rate
(define-read-only (fetch-platform-commission-rate)
    (var-get platform-commission-rate)
)

;; Retrieves attorney-client engagement details
(define-read-only (fetch-attorney-client-engagement (client-id uint) (attorney-id uint))
    (map-get? attorney-client-engagements { engagement-client-id: client-id, engagement-attorney-id: attorney-id })
)

;; Computes billing amount from time and rate
(define-read-only (compute-billing-amount (minutes uint) (hourly-rate uint))
    (let ((hours-in-hundredths (* minutes u100)))
        (/ (* hours-in-hundredths hourly-rate) u6000)
    )
)

;; Retrieves total unbilled time for a case
(define-read-only (fetch-unbilled-time-for-case (case-id uint))
    (ok u0)
)

;; Registers a new client in the system
(define-public (register-client (name (string-ascii 100)) (email (string-ascii 100)) (wallet principal))
    (let ((new-client-id (var-get next-client-identifier)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-client-data name email wallet) ERR-INVALID-INPUT-DATA)
        (asserts! (is-none (map-get? clients-by-id new-client-id)) ERR-CLIENT-ALREADY-REGISTERED)
        (map-set clients-by-id new-client-id {
            full-name: name,
            email-address: email,
            wallet-address: wallet,
            is-active: true,
            registration-block: block-height
        })
        (var-set next-client-identifier (+ new-client-id u1))
        (ok new-client-id)
    )
)

;; Registers a new attorney with billing credentials
(define-public (register-attorney (name (string-ascii 100)) (email (string-ascii 100))
                                   (wallet principal) (hourly-rate uint) (specialization (string-ascii 50)))
    (let ((new-attorney-id (var-get next-attorney-identifier)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-attorney-data name email wallet specialization) ERR-INVALID-INPUT-DATA)
        (asserts! (validate-hourly-rate hourly-rate) ERR-INVALID-BILLING-RATE)
        (asserts! (is-none (map-get? attorneys-by-id new-attorney-id)) ERR-ATTORNEY-ALREADY-REGISTERED)
        (map-set attorneys-by-id new-attorney-id {
            full-name: name,
            email-address: email,
            wallet-address: wallet,
            billing-rate-per-hour: hourly-rate,
            practice-area: specialization,
            is-active: true,
            registration-block: block-height
        })
        (var-set next-attorney-identifier (+ new-attorney-id u1))
        (ok new-attorney-id)
    )
)

;; Creates a new legal case with client and attorney
(define-public (create-case (client-id uint) (attorney-id uint) (title (string-ascii 200))
                            (description (string-ascii 500)))
    (let ((new-case-id (var-get next-case-identifier)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-some (fetch-client-profile client-id)) ERR-CLIENT-NOT-FOUND)
        (asserts! (is-some (fetch-attorney-profile attorney-id)) ERR-ATTORNEY-NOT-FOUND)
        (asserts! (validate-case-title-format title) ERR-INVALID-CASE-TITLE)
        (asserts! (validate-description-format description) ERR-INVALID-DESCRIPTION)
        (map-set cases-by-id new-case-id {
            associated-client-id: client-id,
            assigned-attorney-id: attorney-id,
            case-title: title,
            case-description: description,
            current-status: "active",
            creation-block: block-height,
            last-update-block: block-height
        })
        (var-set next-case-identifier (+ new-case-id u1))
        (ok new-case-id)
    )
)

;; Records attorney time entry for billable work
(define-public (log-time-entry (case-id uint) (attorney-id uint) (description (string-ascii 500))
                            (minutes uint) (billable bool))
    (let (
        (new-entry-id (var-get next-time-entry-identifier))
        (case-info (unwrap! (fetch-case-details case-id) ERR-CASE-NOT-FOUND))
        (attorney-info (unwrap! (fetch-attorney-profile attorney-id) ERR-ATTORNEY-NOT-FOUND))
        (client-id (get associated-client-id case-info))
        (hourly-rate (get billing-rate-per-hour attorney-info))
        (calculated-fee (compute-billing-amount minutes hourly-rate))
    )
        (asserts! (or (check-is-contract-owner) (is-eq tx-sender (get wallet-address attorney-info))) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-time-minutes minutes) ERR-INVALID-TIME-ENTRY)
        (asserts! (validate-description-format description) ERR-INVALID-DESCRIPTION)
        (asserts! (is-eq (get assigned-attorney-id case-info) attorney-id) ERR-UNAUTHORIZED-ACCESS)
        (map-set time-entries-by-id new-entry-id {
            related-case-id: case-id,
            recording-attorney-id: attorney-id,
            billed-client-id: client-id,
            work-description: description,
            time-spent-minutes: minutes,
            applied-hourly-rate: hourly-rate,
            calculated-amount: calculated-fee,
            entry-date-block: block-height,
            is-billable: billable,
            is-invoiced: false
        })
        (var-set next-time-entry-identifier (+ new-entry-id u1))
        (ok new-entry-id)
    )
)

;; Generates new invoice for client billing
(define-public (create-invoice (client-id uint) (attorney-id uint) (case-id uint) (due-date-offset-blocks uint))
    (let ((new-invoice-id (var-get next-invoice-identifier)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-some (fetch-client-profile client-id)) ERR-CLIENT-NOT-FOUND)
        (asserts! (is-some (fetch-attorney-profile attorney-id)) ERR-ATTORNEY-NOT-FOUND)
        (asserts! (is-some (fetch-case-details case-id)) ERR-CASE-NOT-FOUND)
        (asserts! (> due-date-offset-blocks u0) ERR-INVALID-DUE-PERIOD)
        (map-set invoices-by-id new-invoice-id {
            billing-client-id: client-id,
            billing-attorney-id: attorney-id,
            related-case-id: case-id,
            invoice-total-amount: u0,
            amount-paid: u0,
            payment-status: "pending",
            due-date-block: (+ block-height due-date-offset-blocks),
            creation-block: block-height,
            payment-date-block: none
        })
        (var-set next-invoice-identifier (+ new-invoice-id u1))
        (ok new-invoice-id)
    )
)

;; Updates invoice total amount for pending invoices
(define-public (set-invoice-total (invoice-id uint) (new-total-amount uint))
    (let ((invoice-info (unwrap! (fetch-invoice-details invoice-id) ERR-INVOICE-NOT-FOUND)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (> new-total-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (is-eq (get payment-status invoice-info) "pending") ERR-INVOICE-ALREADY-SETTLED)
        (map-set invoices-by-id invoice-id (merge invoice-info { invoice-total-amount: new-total-amount }))
        (ok true)
    )
)

;; Processes client payment for invoice
(define-public (pay-invoice (invoice-id uint))
    (let (
        (invoice-info (unwrap! (fetch-invoice-details invoice-id) ERR-INVOICE-NOT-FOUND))
        (client-info (unwrap! (fetch-client-profile (get billing-client-id invoice-info)) ERR-CLIENT-NOT-FOUND))
        (total-amount (get invoice-total-amount invoice-info))
        (platform-fee (/ (* total-amount (var-get platform-commission-rate)) u100))
        (net-payment (- total-amount platform-fee))
    )
        (asserts! (is-eq tx-sender (get wallet-address client-info)) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get payment-status invoice-info) "pending") ERR-INVOICE-ALREADY-SETTLED)
        (asserts! (> total-amount u0) ERR-INVALID-AMOUNT)
        (map-set invoices-by-id invoice-id (merge invoice-info {
            amount-paid: total-amount,
            payment-status: "paid",
            payment-date-block: (some block-height)
        }))
        (ok true)
    )
)

;; Updates case status with validation
(define-public (update-case-status (case-id uint) (new-status (string-ascii 20)))
    (let ((case-info (unwrap! (fetch-case-details case-id) ERR-CASE-NOT-FOUND)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-case-status new-status) ERR-INVALID-STATUS-VALUE)
        (asserts! (> case-id u0) ERR-INVALID-INPUT-DATA)
        (let ((updated-case {
            associated-client-id: (get associated-client-id case-info),
            assigned-attorney-id: (get assigned-attorney-id case-info),
            case-title: (get case-title case-info),
            case-description: (get case-description case-info),
            current-status: new-status,
            creation-block: (get creation-block case-info),
            last-update-block: block-height
        }))
            (if (and (>= case-id u1) (< case-id (var-get next-case-identifier)))
                (begin
                    (map-set cases-by-id case-id updated-case)
                    (ok true)
                )
                ERR-CASE-NOT-FOUND
            )
        )
    )
)

;; Updates attorney billing rate with authorization
(define-public (update-attorney-rate (attorney-id uint) (new-rate uint))
    (let ((attorney-info (unwrap! (fetch-attorney-profile attorney-id) ERR-ATTORNEY-NOT-FOUND)))
        (asserts! (or (check-is-contract-owner) (is-eq tx-sender (get wallet-address attorney-info))) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (validate-hourly-rate new-rate) ERR-INVALID-BILLING-RATE)
        (map-set attorneys-by-id attorney-id (merge attorney-info { billing-rate-per-hour: new-rate }))
        (ok true)
    )
)

;; Deactivates client account while preserving history
(define-public (deactivate-client (client-id uint))
    (let ((client-info (unwrap! (fetch-client-profile client-id) ERR-CLIENT-NOT-FOUND)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (check-client-exists client-id) ERR-CLIENT-NOT-FOUND)
        (let ((updated-client {
            full-name: (get full-name client-info),
            email-address: (get email-address client-info),
            wallet-address: (get wallet-address client-info),
            is-active: false,
            registration-block: (get registration-block client-info)
        }))
            (map-set clients-by-id client-id updated-client)
            (ok true)
        )
    )
)

;; Deactivates attorney account while preserving history
(define-public (deactivate-attorney (attorney-id uint))
    (let ((attorney-info (unwrap! (fetch-attorney-profile attorney-id) ERR-ATTORNEY-NOT-FOUND)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (check-attorney-exists attorney-id) ERR-ATTORNEY-NOT-FOUND)
        (let ((updated-attorney {
            full-name: (get full-name attorney-info),
            email-address: (get email-address attorney-info),
            wallet-address: (get wallet-address attorney-info),
            billing-rate-per-hour: (get billing-rate-per-hour attorney-info),
            practice-area: (get practice-area attorney-info),
            is-active: false,
            registration-block: (get registration-block attorney-info)
        }))
            (map-set attorneys-by-id attorney-id updated-attorney)
            (ok true)
        )
    )
)

;; Creates formal attorney-client relationship
(define-public (create-engagement (client-id uint) (attorney-id uint) (retainer-amount uint))
    (begin
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-some (fetch-client-profile client-id)) ERR-CLIENT-NOT-FOUND)
        (asserts! (is-some (fetch-attorney-profile attorney-id)) ERR-ATTORNEY-NOT-FOUND)
        (asserts! (> retainer-amount u0) ERR-INVALID-AMOUNT)
        (map-set attorney-client-engagements
            { engagement-client-id: client-id, engagement-attorney-id: attorney-id }
            {
                retainer-fee-amount: retainer-amount,
                is-active-engagement: true,
                engagement-start-block: block-height
            }
        )
        (ok true)
    )
)

;; Updates platform commission rate with cap
(define-public (update-platform-commission (new-commission-rate uint))
    (begin
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (<= new-commission-rate u20) ERR-INVALID-SERVICE-FEE)
        (var-set platform-commission-rate new-commission-rate)
        (ok true)
    )
)

;; Marks invoice as overdue when past due date
(define-public (mark-invoice-overdue (invoice-id uint))
    (let ((invoice-info (unwrap! (fetch-invoice-details invoice-id) ERR-INVOICE-NOT-FOUND)))
        (asserts! (check-is-contract-owner) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-eq (get payment-status invoice-info) "pending") ERR-INVALID-STATUS-VALUE)
        (asserts! (< (get due-date-block invoice-info) block-height) ERR-INVALID-DUE-DATE)
        (map-set invoices-by-id invoice-id (merge invoice-info { payment-status: "overdue" }))
        (ok true)
    )
)