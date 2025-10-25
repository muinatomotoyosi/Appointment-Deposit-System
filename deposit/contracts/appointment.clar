;; Appointment Deposit System
;; A robust smart contract for managing appointments with deposit guarantees

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_APPOINTMENT_EXISTS (err u101))
(define-constant ERR_APPOINTMENT_NOT_FOUND (err u102))
(define-constant ERR_INVALID_DEPOSIT (err u103))
(define-constant ERR_APPOINTMENT_COMPLETED (err u104))
(define-constant ERR_APPOINTMENT_CANCELLED (err u105))
(define-constant ERR_INVALID_STATUS (err u106))
(define-constant ERR_TRANSFER_FAILED (err u107))
(define-constant ERR_INSUFFICIENT_FUNDS (err u108))
(define-constant ERR_INVALID_TIME (err u109))
(define-constant ERR_TOO_LATE_TO_CANCEL (err u110))

;; Appointment Status
(define-constant STATUS_PENDING u1)
(define-constant STATUS_CONFIRMED u2)
(define-constant STATUS_COMPLETED u3)
(define-constant STATUS_CANCELLED u4)
(define-constant STATUS_NO_SHOW u5)

;; Configuration
(define-data-var minimum-deposit uint u1000000) ;; 1 STX in microSTX
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee
(define-data-var cancellation-deadline uint u86400) ;; 24 hours in seconds
(define-data-var appointment-counter uint u0)

;; Data Maps
(define-map appointments
    uint
    {
        client: principal,
        provider: principal,
        deposit-amount: uint,
        scheduled-time: uint,
        status: uint,
        created-at: uint,
        completed-at: (optional uint),
        notes: (string-ascii 256)
    }
)

(define-map user-appointments
    principal
    (list 100 uint)
)

(define-map provider-stats
    principal
    {
        total-appointments: uint,
        completed: uint,
        cancelled: uint,
        no-shows: uint,
        total-earned: uint
    }
)

(define-map client-stats
    principal
    {
        total-appointments: uint,
        completed: uint,
        cancelled: uint,
        no-shows: uint
    }
)

;; Read-only functions
(define-read-only (get-appointment (appointment-id uint))
    (map-get? appointments appointment-id)
)

(define-read-only (get-user-appointments (user principal))
    (default-to (list) (map-get? user-appointments user))
)

(define-read-only (get-provider-stats (provider principal))
    (default-to 
        {total-appointments: u0, completed: u0, cancelled: u0, no-shows: u0, total-earned: u0}
        (map-get? provider-stats provider)
    )
)

(define-read-only (get-client-stats (client principal))
    (default-to 
        {total-appointments: u0, completed: u0, cancelled: u0, no-shows: u0}
        (map-get? client-stats client)
    )
)

(define-read-only (get-minimum-deposit)
    (var-get minimum-deposit)
)

(define-read-only (get-platform-fee-percentage)
    (var-get platform-fee-percentage)
)

(define-read-only (get-cancellation-deadline)
    (var-get cancellation-deadline)
)

(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-percentage)) u100)
)

;; Private functions
(define-private (add-appointment-to-user (user principal) (appointment-id uint))
    (let ((current-list (default-to (list) (map-get? user-appointments user))))
        (map-set user-appointments user (unwrap-panic (as-max-len? (append current-list appointment-id) u100)))
    )
)

(define-private (update-provider-stats (provider principal) (status uint) (amount uint))
    (let ((stats (get-provider-stats provider)))
        (map-set provider-stats provider
            (merge stats
                {
                    total-appointments: (+ (get total-appointments stats) u1),
                    completed: (if (is-eq status STATUS_COMPLETED) (+ (get completed stats) u1) (get completed stats)),
                    cancelled: (if (is-eq status STATUS_CANCELLED) (+ (get cancelled stats) u1) (get cancelled stats)),
                    no-shows: (if (is-eq status STATUS_NO_SHOW) (+ (get no-shows stats) u1) (get no-shows stats)),
                    total-earned: (if (is-eq status STATUS_COMPLETED) (+ (get total-earned stats) amount) (get total-earned stats))
                }
            )
        )
    )
)

(define-private (update-client-stats (client principal) (status uint))
    (let ((stats (get-client-stats client)))
        (map-set client-stats client
            (merge stats
                {
                    total-appointments: (+ (get total-appointments stats) u1),
                    completed: (if (is-eq status STATUS_COMPLETED) (+ (get completed stats) u1) (get completed stats)),
                    cancelled: (if (is-eq status STATUS_CANCELLED) (+ (get cancelled stats) u1) (get cancelled stats)),
                    no-shows: (if (is-eq status STATUS_NO_SHOW) (+ (get no-shows stats) u1) (get no-shows stats))
                }
            )
        )
    )
)

;; Public functions
(define-public (create-appointment (provider principal) (deposit-amount uint) (scheduled-time uint) (notes (string-ascii 256)))
    (let
        (
            (appointment-id (+ (var-get appointment-counter) u1))
            (current-time block-height)
        )
        (asserts! (>= deposit-amount (var-get minimum-deposit)) ERR_INVALID_DEPOSIT)
        (asserts! (> scheduled-time current-time) ERR_INVALID_TIME)
        (asserts! (not (is-eq tx-sender provider)) ERR_UNAUTHORIZED)
        
        (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
        
        (map-set appointments appointment-id
            {
                client: tx-sender,
                provider: provider,
                deposit-amount: deposit-amount,
                scheduled-time: scheduled-time,
                status: STATUS_PENDING,
                created-at: current-time,
                completed-at: none,
                notes: notes
            }
        )
        
        (add-appointment-to-user tx-sender appointment-id)
        (add-appointment-to-user provider appointment-id)
        (var-set appointment-counter appointment-id)
        
        (ok appointment-id)
    )
)

(define-public (confirm-appointment (appointment-id uint))
    (let ((appointment (unwrap! (map-get? appointments appointment-id) ERR_APPOINTMENT_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get provider appointment)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status appointment) STATUS_PENDING) ERR_INVALID_STATUS)
        
        (map-set appointments appointment-id (merge appointment {status: STATUS_CONFIRMED}))
        (ok true)
    )
)

(define-public (complete-appointment (appointment-id uint))
    (let
        (
            (appointment (unwrap! (map-get? appointments appointment-id) ERR_APPOINTMENT_NOT_FOUND))
            (deposit (get deposit-amount appointment))
            (provider (get provider appointment))
            (client (get client appointment))
            (platform-fee (calculate-platform-fee deposit))
            (provider-payment (- deposit platform-fee))
        )
        (asserts! (is-eq tx-sender provider) ERR_UNAUTHORIZED)
        (asserts! (or (is-eq (get status appointment) STATUS_PENDING) (is-eq (get status appointment) STATUS_CONFIRMED)) ERR_INVALID_STATUS)
        
        (try! (as-contract (stx-transfer? provider-payment tx-sender provider)))
        (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT_OWNER)))
        
        (map-set appointments appointment-id 
            (merge appointment 
                {
                    status: STATUS_COMPLETED,
                    completed-at: (some block-height)
                }
            )
        )
        
        (update-provider-stats provider STATUS_COMPLETED provider-payment)
        (update-client-stats client STATUS_COMPLETED)
        
        (ok true)
    )
)

(define-public (cancel-appointment (appointment-id uint))
    (let
        (
            (appointment (unwrap! (map-get? appointments appointment-id) ERR_APPOINTMENT_NOT_FOUND))
            (current-time block-height)
            (time-until-appointment (- (get scheduled-time appointment) current-time))
            (deposit (get deposit-amount appointment))
            (client (get client appointment))
            (provider (get provider appointment))
        )
        (asserts! (is-eq tx-sender client) ERR_UNAUTHORIZED)
        (asserts! (or (is-eq (get status appointment) STATUS_PENDING) (is-eq (get status appointment) STATUS_CONFIRMED)) ERR_INVALID_STATUS)
        (asserts! (>= time-until-appointment (var-get cancellation-deadline)) ERR_TOO_LATE_TO_CANCEL)
        
        (try! (as-contract (stx-transfer? deposit tx-sender client)))
        
        (map-set appointments appointment-id (merge appointment {status: STATUS_CANCELLED}))
        
        (update-provider-stats provider STATUS_CANCELLED u0)
        (update-client-stats client STATUS_CANCELLED)
        
        (ok true)
    )
)

(define-public (mark-no-show (appointment-id uint))
    (let
        (
            (appointment (unwrap! (map-get? appointments appointment-id) ERR_APPOINTMENT_NOT_FOUND))
            (deposit (get deposit-amount appointment))
            (provider (get provider appointment))
            (client (get client appointment))
            (platform-fee (calculate-platform-fee deposit))
            (provider-payment (- deposit platform-fee))
        )
        (asserts! (is-eq tx-sender provider) ERR_UNAUTHORIZED)
        (asserts! (or (is-eq (get status appointment) STATUS_PENDING) (is-eq (get status appointment) STATUS_CONFIRMED)) ERR_INVALID_STATUS)
        (asserts! (>= block-height (get scheduled-time appointment)) ERR_INVALID_TIME)
        
        (try! (as-contract (stx-transfer? provider-payment tx-sender provider)))
        (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT_OWNER)))
        
        (map-set appointments appointment-id (merge appointment {status: STATUS_NO_SHOW}))
        
        (update-provider-stats provider STATUS_NO_SHOW provider-payment)
        (update-client-stats client STATUS_NO_SHOW)
        
        (ok true)
    )
)

;; Admin functions
(define-public (set-minimum-deposit (new-minimum uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set minimum-deposit new-minimum)
        (ok true)
    )
)

(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee u100) ERR_INVALID_DEPOSIT)
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

(define-public (set-cancellation-deadline (new-deadline uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set cancellation-deadline new-deadline)
        (ok true)
    )
)