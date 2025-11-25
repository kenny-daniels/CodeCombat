;; title: CodeCombat
;; version: 1.0.0
;; summary: Programming competition platform with automated judging
;; description: Manages coding competitions with test case validation, efficiency scoring, and time-based rankings

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-COMPETITION-NOT-FOUND (err u101))
(define-constant ERR-COMPETITION-CLOSED (err u102))
(define-constant ERR-ALREADY-REGISTERED (err u103))
(define-constant ERR-NOT-REGISTERED (err u104))
(define-constant ERR-INVALID-SCORE (err u105))
(define-constant ERR-ALREADY-SUBMITTED (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-COMPETITION-ACTIVE (err u108))
(define-constant ERR-NO-SUBMISSIONS (err u109))
(define-constant ERR-INVALID-PARAMETERS (err u110))

;; Data Variables
(define-data-var competition-counter uint u0)

;; Data Maps

;; Competition details
(define-map competitions
    uint
    {
        creator: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        prize-pool: uint,
        entry-fee: uint,
        start-block: uint,
        end-block: uint,
        max-participants: uint,
        participant-count: uint,
        is-active: bool,
        is-finalized: bool,
        winner: (optional principal)
    }
)

;; Track participants in each competition
(define-map participants
    { competition-id: uint, participant: principal }
    {
        registered-block: uint,
        has-submitted: bool
    }
)

;; Store submissions with scores
(define-map submissions
    { competition-id: uint, participant: principal }
    {
        submission-block: uint,
        test-cases-passed: uint,
        total-test-cases: uint,
        efficiency-score: uint,  ;; 0-100 scale
        completion-time: uint,   ;; blocks taken to submit
        total-score: uint        ;; calculated final score
    }
)

;; Leaderboard - track top score for each competition
(define-map leaderboard
    uint
    (list 100 { participant: principal, score: uint })
)

;; Public Functions

;; Create a new programming competition
(define-public (create-competition
    (title (string-ascii 100))
    (description (string-ascii 500))
    (entry-fee uint)
    (start-block uint)
    (end-block uint)
    (max-participants uint))
    (let
        (
            (competition-id (+ (var-get competition-counter) u1))
        )
        ;; Validate parameters
        (asserts! (> end-block start-block) ERR-INVALID-PARAMETERS)
        (asserts! (> end-block stacks-block-height) ERR-INVALID-PARAMETERS)
        (asserts! (> max-participants u0) ERR-INVALID-PARAMETERS)

        ;; Create competition
        (map-set competitions competition-id
            {
                creator: tx-sender,
                title: title,
                description: description,
                prize-pool: u0,
                entry-fee: entry-fee,
                start-block: start-block,
                end-block: end-block,
                max-participants: max-participants,
                participant-count: u0,
                is-active: true,
                is-finalized: false,
                winner: none
            }
        )

        ;; Increment counter
        (var-set competition-counter competition-id)

        (ok competition-id)
    )
)

;; Register for a competition
(define-public (register-for-competition (competition-id uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-COMPETITION-NOT-FOUND))
            (entry-fee (get entry-fee competition))
        )
        ;; Validate competition is active and not full
        (asserts! (get is-active competition) ERR-COMPETITION-CLOSED)
        (asserts! (< (get participant-count competition) (get max-participants competition)) ERR-INVALID-PARAMETERS)
        (asserts! (<= (get start-block competition) stacks-block-height) ERR-COMPETITION-CLOSED)
        (asserts! (> (get end-block competition) stacks-block-height) ERR-COMPETITION-CLOSED)

        ;; Check not already registered
        (asserts! (is-none (map-get? participants { competition-id: competition-id, participant: tx-sender }))
            ERR-ALREADY-REGISTERED)

        ;; Transfer entry fee if required
        (if (> entry-fee u0)
            (try! (stx-transfer? entry-fee tx-sender (as-contract tx-sender)))
            true
        )

        ;; Register participant
        (map-set participants
            { competition-id: competition-id, participant: tx-sender }
            {
                registered-block: stacks-block-height,
                has-submitted: false
            }
        )

        ;; Update participant count and prize pool
        (map-set competitions competition-id
            (merge competition {
                participant-count: (+ (get participant-count competition) u1),
                prize-pool: (+ (get prize-pool competition) entry-fee)
            })
        )

        (ok true)
    )
)

;; Submit solution with test results
(define-public (submit-solution
    (competition-id uint)
    (test-cases-passed uint)
    (total-test-cases uint)
    (efficiency-score uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-COMPETITION-NOT-FOUND))
            (participant-data (unwrap! (map-get? participants { competition-id: competition-id, participant: tx-sender })
                ERR-NOT-REGISTERED))
            (registered-block (get registered-block participant-data))
            (completion-time (- stacks-block-height registered-block))
            (calculated-score (calculate-total-score test-cases-passed total-test-cases efficiency-score completion-time))
        )
        ;; Validate competition is active and ongoing
        (asserts! (get is-active competition) ERR-COMPETITION-CLOSED)
        (asserts! (>= stacks-block-height (get start-block competition)) ERR-COMPETITION-CLOSED)
        (asserts! (< stacks-block-height (get end-block competition)) ERR-COMPETITION-CLOSED)

        ;; Check not already submitted
        (asserts! (not (get has-submitted participant-data)) ERR-ALREADY-SUBMITTED)

        ;; Validate scores
        (asserts! (<= test-cases-passed total-test-cases) ERR-INVALID-SCORE)
        (asserts! (<= efficiency-score u100) ERR-INVALID-SCORE)
        (asserts! (> total-test-cases u0) ERR-INVALID-SCORE)

        ;; Store submission
        (map-set submissions
            { competition-id: competition-id, participant: tx-sender }
            {
                submission-block: stacks-block-height,
                test-cases-passed: test-cases-passed,
                total-test-cases: total-test-cases,
                efficiency-score: efficiency-score,
                completion-time: completion-time,
                total-score: calculated-score
            }
        )

        ;; Mark as submitted
        (map-set participants
            { competition-id: competition-id, participant: tx-sender }
            (merge participant-data { has-submitted: true })
        )

        (ok calculated-score)
    )
)

;; Finalize competition and determine winner
(define-public (finalize-competition (competition-id uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-COMPETITION-NOT-FOUND))
        )
        ;; Only creator or contract owner can finalize
        (asserts! (or (is-eq tx-sender (get creator competition)) (is-eq tx-sender CONTRACT-OWNER))
            ERR-NOT-AUTHORIZED)

        ;; Competition must be ended
        (asserts! (>= stacks-block-height (get end-block competition)) ERR-COMPETITION-ACTIVE)
        (asserts! (not (get is-finalized competition)) ERR-COMPETITION-CLOSED)

        ;; Mark as finalized
        (map-set competitions competition-id
            (merge competition { is-finalized: true })
        )

        (ok true)
    )
)

;; Claim prize (winner can claim after finalization)
(define-public (claim-prize (competition-id uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-COMPETITION-NOT-FOUND))
            (winner (unwrap! (get winner competition) ERR-NO-SUBMISSIONS))
            (prize-pool (get prize-pool competition))
        )
        ;; Must be finalized
        (asserts! (get is-finalized competition) ERR-COMPETITION-ACTIVE)

        ;; Must be the winner
        (asserts! (is-eq tx-sender winner) ERR-NOT-AUTHORIZED)

        ;; Transfer prize
        (if (> prize-pool u0)
            (try! (as-contract (stx-transfer? prize-pool tx-sender winner)))
            true
        )

        ;; Clear prize pool to prevent double claiming
        (map-set competitions competition-id
            (merge competition { prize-pool: u0 })
        )

        (ok prize-pool)
    )
)

;; Set winner manually (for creator/owner after competition ends)
(define-public (set-winner (competition-id uint) (winner principal))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-COMPETITION-NOT-FOUND))
            (participant-data (unwrap! (map-get? participants { competition-id: competition-id, participant: winner })
                ERR-NOT-REGISTERED))
        )
        ;; Only creator or contract owner
        (asserts! (or (is-eq tx-sender (get creator competition)) (is-eq tx-sender CONTRACT-OWNER))
            ERR-NOT-AUTHORIZED)

        ;; Competition must be finalized
        (asserts! (get is-finalized competition) ERR-COMPETITION-ACTIVE)

        ;; Winner must have submitted
        (asserts! (get has-submitted participant-data) ERR-NO-SUBMISSIONS)

        ;; Set winner
        (map-set competitions competition-id
            (merge competition { winner: (some winner) })
        )

        (ok true)
    )
)

;; Cancel competition (only before it starts)
(define-public (cancel-competition (competition-id uint))
    (let
        (
            (competition (unwrap! (map-get? competitions competition-id) ERR-COMPETITION-NOT-FOUND))
        )
        ;; Only creator can cancel
        (asserts! (is-eq tx-sender (get creator competition)) ERR-NOT-AUTHORIZED)

        ;; Can only cancel before start
        (asserts! (< stacks-block-height (get start-block competition)) ERR-COMPETITION-ACTIVE)

        ;; Mark as inactive
        (map-set competitions competition-id
            (merge competition { is-active: false })
        )

        (ok true)
    )
)

;; Read-Only Functions

;; Get competition details
(define-read-only (get-competition (competition-id uint))
    (ok (map-get? competitions competition-id))
)

;; Get participant status
(define-read-only (get-participant-status (competition-id uint) (participant principal))
    (ok (map-get? participants { competition-id: competition-id, participant: participant }))
)

;; Get submission details
(define-read-only (get-submission (competition-id uint) (participant principal))
    (ok (map-get? submissions { competition-id: competition-id, participant: participant }))
)

;; Check if user is registered
(define-read-only (is-registered (competition-id uint) (participant principal))
    (ok (is-some (map-get? participants { competition-id: competition-id, participant: participant })))
)

;; Get total competitions count
(define-read-only (get-competition-count)
    (ok (var-get competition-counter))
)

;; Private Functions

;; Calculate total score based on multiple factors
;; Formula: (test-cases-passed/total * 40) + (efficiency * 0.3) + (time-bonus * 30)
(define-private (calculate-total-score
    (test-cases-passed uint)
    (total-test-cases uint)
    (efficiency-score uint)
    (completion-time uint))
    (let
        (
            ;; Test case score: 40 points max
            (test-score (/ (* test-cases-passed u40) total-test-cases))

            ;; Efficiency score: 30 points max (efficiency-score is 0-100)
            (efficiency-points (/ (* efficiency-score u30) u100))

            ;; Time bonus: 30 points max, decreases with time
            ;; Faster submissions get more points (inverse relationship)
            (time-bonus (if (<= completion-time u10)
                u30
                (if (<= completion-time u50)
                    u20
                    (if (<= completion-time u100)
                        u10
                        u5
                    )
                )
            ))

            (total (+ (+ test-score efficiency-points) time-bonus))
        )
        total
    )
)
