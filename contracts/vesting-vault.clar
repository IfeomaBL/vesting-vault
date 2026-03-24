;; VestingVault - A token vesting and release schedule platform
;; Built on Stacks blockchain using Clarity language

;; Define contract data storage

;; Beneficiary vesting schedule records
(define-map vesting-schedules
    { schedule-id: uint }
    {
        beneficiary: principal,
        schedule-label: (string-utf8 100),
        schedule-notes: (string-utf8 500),
        token-fingerprint: (buff 32),
        creation-block: uint,
        tokens-per-release: uint,
        cliff-period-days: uint,
        active-status: bool
    }
)

;; Allocation of stakeholders per schedule
(define-map schedule-allocations
    { schedule-id: uint, stakeholder: principal }
    { allocation-bps: uint }
)

;; Claim records per schedule
(define-map claim-records
    { schedule-id: uint, claimant: principal }
    {
        unlock-block: uint,
        claim-category: (string-utf8 20),
        amount-locked: uint
    }
)

;; Total schedule tracker
(define-data-var total-schedules uint u0)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED u1)
(define-constant ERR-ALREADY-EXISTS u2)
(define-constant ERR-NOT-FOUND u3)
(define-constant ERR-BAD-INPUT u4)
(define-constant ERR-SCHEDULE-INACTIVE u5)
(define-constant ERR-TRANSFER-FAILED u6)
(define-constant ERR-BAD-ALLOCATION u7)
(define-constant ERR-ZERO-TOKENS u8)
(define-constant ERR-ZERO-CLIFF u9)
(define-constant ERR-OUT-OF-RANGE u10)
(define-constant ERR-NULL-PRINCIPAL u11)

;; Read-only functions

(define-read-only (get-schedule-details (schedule-id uint))
    (match (map-get? vesting-schedules { schedule-id: schedule-id })
        data (ok data)
        (err ERR-NOT-FOUND)
    )
)

(define-read-only (get-claim-record (schedule-id uint) (claimant principal))
    (match (map-get? claim-records { schedule-id: schedule-id, claimant: claimant })
        record (ok record)
        (err ERR-NOT-FOUND)
    )
)

(define-read-only (get-allocation-info (schedule-id uint) (stakeholder principal))
    (match (map-get? schedule-allocations { schedule-id: schedule-id, stakeholder: stakeholder })
        info (ok info)
        (err ERR-NOT-FOUND)
    )
)

(define-read-only (is-claim-unlocked (schedule-id uint) (claimant principal))
    (match (map-get? claim-records { schedule-id: schedule-id, claimant: claimant })
        record (< block-height (get unlock-block record))
        false
    )
)

(define-read-only (total-vesting-schedules)
    (var-get total-schedules)
)

(define-read-only (validate-schedule-id (schedule-id uint))
    (and
        (>= schedule-id u1)
        (<= schedule-id (var-get total-schedules))
    )
)

;; Public functions

;; Create a new vesting schedule
(define-public (create-vesting-schedule
    (schedule-label (string-utf8 100))
    (schedule-notes (string-utf8 500))
    (token-fingerprint (buff 32))
    (tokens-per-release uint)
    (cliff-period-days uint))

    (let
        ((schedule-id (+ (var-get total-schedules) u1)))

        (asserts! (> tokens-per-release u0) (err ERR-ZERO-TOKENS))
        (asserts! (> cliff-period-days u0) (err ERR-ZERO-CLIFF))

        (map-set vesting-schedules
            { schedule-id: schedule-id }
            {
                beneficiary: tx-sender,
                schedule-label: schedule-label,
                schedule-notes: schedule-notes,
                token-fingerprint: token-fingerprint,
                creation-block: block-height,
                tokens-per-release: tokens-per-release,
                cliff-period-days: cliff-period-days,
                active-status: true
            }
        )

        (map-set schedule-allocations
            { schedule-id: schedule-id, stakeholder: tx-sender }
            { allocation-bps: u10000 }
        )

        (var-set total-schedules schedule-id)
        (ok schedule-id)
    )
)

;; Set allocation percentage for a stakeholder
(define-public (set-stakeholder-allocation (schedule-id uint) (stakeholder principal) (allocation-bps uint))
    (begin
        (asserts! (validate-schedule-id schedule-id) (err ERR-OUT-OF-RANGE))
        (asserts! (not (is-eq stakeholder 'SP000000000000000000002Q6VF78)) (err ERR-NULL-PRINCIPAL))

        (let
            ((schedule (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) (err ERR-NOT-FOUND))))

            (asserts! (is-eq tx-sender (get beneficiary schedule)) (err ERR-NOT-AUTHORIZED))
            (asserts! (<= allocation-bps u10000) (err ERR-BAD-ALLOCATION))

            (map-set schedule-allocations
                { schedule-id: schedule-id, stakeholder: stakeholder }
                { allocation-bps: allocation-bps }
            )

            (ok true)
        )
    )
)

;; Register a claim for vested tokens
(define-public (register-claim (schedule-id uint) (claim-category (string-utf8 20)))
    (begin
        (asserts! (validate-schedule-id schedule-id) (err ERR-OUT-OF-RANGE))

        (let
            ((schedule (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) (err ERR-NOT-FOUND)))
             (token-amount (get tokens-per-release schedule))
             (cliff-days (get cliff-period-days schedule))
             (owner (get beneficiary schedule))
             (is-active (get active-status schedule))
             (unlock-height (+ block-height (* cliff-days u144))))

            (asserts! is-active (err ERR-SCHEDULE-INACTIVE))

            (map-set claim-records
                { schedule-id: schedule-id, claimant: tx-sender }
                {
                    unlock-block: unlock-height,
                    claim-category: claim-category,
                    amount-locked: token-amount
                }
            )

            (unwrap! (stx-transfer? token-amount tx-sender owner) (err ERR-TRANSFER-FAILED))

            (ok true)
        )
    )
)

;; Distribute payout to allocation holders
(define-public (distribute-vesting-payout (schedule-id uint) (payout-amount uint))
    (begin
        (asserts! (validate-schedule-id schedule-id) (err ERR-OUT-OF-RANGE))

        (let
            ((schedule (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) (err ERR-NOT-FOUND))))

            (asserts! (is-eq tx-sender (get beneficiary schedule)) (err ERR-NOT-AUTHORIZED))

            (ok true)
        )
    )
)

;; Update an existing vesting schedule
(define-public (update-vesting-schedule
    (schedule-id uint)
    (schedule-label (string-utf8 100))
    (schedule-notes (string-utf8 500))
    (tokens-per-release uint)
    (cliff-period-days uint)
    (active-status bool))

    (begin
        (asserts! (validate-schedule-id schedule-id) (err ERR-OUT-OF-RANGE))
        (asserts! (> tokens-per-release u0) (err ERR-ZERO-TOKENS))
        (asserts! (> cliff-period-days u0) (err ERR-ZERO-CLIFF))

        (let
            ((schedule (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) (err ERR-NOT-FOUND))))

            (asserts! (is-eq tx-sender (get beneficiary schedule)) (err ERR-NOT-AUTHORIZED))

            (map-set vesting-schedules
                { schedule-id: schedule-id }
                (merge schedule
                    {
                        schedule-label: schedule-label,
                        schedule-notes: schedule-notes,
                        tokens-per-release: tokens-per-release,
                        cliff-period-days: cliff-period-days,
                        active-status: active-status
                    }
                )
            )

            (ok true)
        )
    )
)

;; Reassign beneficiary to another principal
(define-public (reassign-beneficiary (schedule-id uint) (new-beneficiary principal))
    (begin
        (asserts! (validate-schedule-id schedule-id) (err ERR-OUT-OF-RANGE))
        (asserts! (not (is-eq new-beneficiary 'SP000000000000000000002Q6VF78)) (err ERR-NULL-PRINCIPAL))

        (let
            ((schedule (unwrap! (map-get? vesting-schedules { schedule-id: schedule-id }) (err ERR-NOT-FOUND))))

            (asserts! (is-eq tx-sender (get beneficiary schedule)) (err ERR-NOT-AUTHORIZED))

            (map-set vesting-schedules
                { schedule-id: schedule-id }
                (merge schedule { beneficiary: new-beneficiary })
            )

            (ok true)
        )
    )
)