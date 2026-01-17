;; title: InstDAO
;; version: 1.0.0
;; summary: Institutional governance contract for rule-making and administrative policy approval
;; description: Features faculty-student participation and multi-phase voting mechanics

;; ========================
;; TRAITS
;; ========================

;; ========================
;; CONSTANTS
;; ========================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-MEMBER (err u101))
(define-constant ERR-NOT-MEMBER (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u103))
(define-constant ERR-INVALID-PHASE (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-VOTING-CLOSED (err u106))
(define-constant ERR-QUORUM-NOT-MET (err u107))
(define-constant ERR-INVALID-ROLE (err u108))
(define-constant ERR-PROPOSAL-EXISTS (err u109))
(define-constant ERR-INVALID-PROPOSAL-TYPE (err u110))
(define-constant ERR-PHASE-TRANSITION-FAILED (err u111))
(define-constant ERR-INSUFFICIENT-VOTING-POWER (err u112))

;; Member roles
(define-constant ROLE-FACULTY u1)
(define-constant ROLE-STUDENT u2)
(define-constant ROLE-ADMIN u3)

;; Proposal types
(define-constant PROPOSAL-TYPE-RULE u1)
(define-constant PROPOSAL-TYPE-POLICY u2)
(define-constant PROPOSAL-TYPE-AMENDMENT u3)

;; Voting phases
(define-constant PHASE-DRAFT u0)
(define-constant PHASE-DISCUSSION u1)
(define-constant PHASE-FACULTY-VOTE u2)
(define-constant PHASE-STUDENT-VOTE u3)
(define-constant PHASE-FINAL-APPROVAL u4)
(define-constant PHASE-EXECUTED u5)
(define-constant PHASE-REJECTED u6)

;; Governance parameters
(define-constant DISCUSSION-DURATION u144) ;; ~1 day in blocks
(define-constant VOTING-DURATION u288) ;; ~2 days in blocks
(define-constant QUORUM-PERCENTAGE u30) ;; 30% quorum required
(define-constant APPROVAL-THRESHOLD u60) ;; 60% approval needed
(define-constant FACULTY-VOTING-WEIGHT u3) ;; Faculty votes count 3x
(define-constant STUDENT-VOTING-WEIGHT u1) ;; Student votes count 1x

;; ========================
;; DATA VARIABLES
;; ========================

(define-data-var contract-owner principal tx-sender)
(define-data-var proposal-nonce uint u0)
(define-data-var total-faculty-members uint u0)
(define-data-var total-student-members uint u0)
(define-data-var governance-paused bool false)

;; ========================
;; DATA MAPS
;; ========================

;; Member information
(define-map members
    principal
    {
        role: uint,
        voting-power: uint,
        joined-at: uint,
        is-active: bool,
        proposals-created: uint,
        votes-cast: uint
    }
)

;; Proposal storage
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 1000),
        proposal-type: uint,
        current-phase: uint,
        created-at: uint,
        discussion-end: uint,
        faculty-vote-end: uint,
        student-vote-end: uint,
        faculty-votes-for: uint,
        faculty-votes-against: uint,
        student-votes-for: uint,
        student-votes-against: uint,
        total-voting-power-for: uint,
        total-voting-power-against: uint,
        is-executed: bool
    }
)

;; Track individual votes
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool,
        voting-power: uint,
        voted-at: uint,
        phase-voted: uint
    }
)

;; Delegate voting power
(define-map delegations
    principal
    principal
)

;; Proposal endorsements for draft phase
(define-map proposal-endorsements
    { proposal-id: uint, endorser: principal }
    bool
)

;; Count endorsements per proposal
(define-map endorsement-counts
    uint
    uint
)

;; ========================
;; PRIVATE FUNCTIONS
;; ========================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if principal is a member
(define-private (is-member (account principal))
    (match (map-get? members account)
        member (get is-active member)
        false
    )
)

;; Check if principal is faculty
(define-private (is-faculty (account principal))
    (match (map-get? members account)
        member (and (is-eq (get role member) ROLE-FACULTY) (get is-active member))
        false
    )
)

;; Check if principal is student
(define-private (is-student (account principal))
    (match (map-get? members account)
        member (and (is-eq (get role member) ROLE-STUDENT) (get is-active member))
        false
    )
)

;; Check if principal is admin
(define-private (is-admin (account principal))
    (match (map-get? members account)
        member (and (is-eq (get role member) ROLE-ADMIN) (get is-active member))
        false
    )
)

;; Get member voting power
(define-private (get-voting-power (account principal))
    (match (map-get? members account)
        member (if (get is-active member) (get voting-power member) u0)
        u0
    )
)

;; Calculate if quorum is met
(define-private (check-quorum (proposal-id uint) (phase uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let (
            (total-votes (if (is-eq phase PHASE-FACULTY-VOTE)
                (+ (get faculty-votes-for proposal) (get faculty-votes-against proposal))
                (+ (get student-votes-for proposal) (get student-votes-against proposal))))
            (total-eligible (if (is-eq phase PHASE-FACULTY-VOTE)
                (var-get total-faculty-members)
                (var-get total-student-members)))
            (quorum-needed (/ (* total-eligible QUORUM-PERCENTAGE) u100))
        )
            (>= total-votes quorum-needed)
        )
        false
    )
)

;; Check if vote passes threshold
(define-private (check-approval-threshold (votes-for uint) (votes-against uint))
    (let (
        (total-votes (+ votes-for votes-against))
    )
        (if (is-eq total-votes u0)
            false
            (>= (/ (* votes-for u100) total-votes) APPROVAL-THRESHOLD)
        )
    )
)

;; ========================
;; PUBLIC FUNCTIONS
;; ========================

;; Initialize contract owner as admin
(define-public (initialize)
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set members tx-sender {
            role: ROLE-ADMIN,
            voting-power: u0,
            joined-at: stacks-block-height,
            is-active: true,
            proposals-created: u0,
            votes-cast: u0
        })
        (ok true)
    )
)

;; Add a new member (admin only)
(define-public (add-member (account principal) (role uint))
    (begin
        (asserts! (or (is-contract-owner) (is-admin tx-sender)) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? members account)) ERR-ALREADY-MEMBER)
        (asserts! (or (is-eq role ROLE-FACULTY) (is-eq role ROLE-STUDENT) (is-eq role ROLE-ADMIN)) ERR-INVALID-ROLE)

        (let (
            (voting-power (if (is-eq role ROLE-FACULTY) FACULTY-VOTING-WEIGHT STUDENT-VOTING-WEIGHT))
        )
            ;; Update member counts
            (if (is-eq role ROLE-FACULTY)
                (var-set total-faculty-members (+ (var-get total-faculty-members) u1))
                (if (is-eq role ROLE-STUDENT)
                    (var-set total-student-members (+ (var-get total-student-members) u1))
                    true
                )
            )

            (map-set members account {
                role: role,
                voting-power: (if (is-eq role ROLE-ADMIN) u0 voting-power),
                joined-at: stacks-block-height,
                is-active: true,
                proposals-created: u0,
                votes-cast: u0
            })
            (ok true)
        )
    )
)

;; Remove a member (admin only)
(define-public (remove-member (account principal))
    (begin
        (asserts! (or (is-contract-owner) (is-admin tx-sender)) ERR-NOT-AUTHORIZED)
        (asserts! (is-some (map-get? members account)) ERR-NOT-MEMBER)

        (match (map-get? members account)
            member
            (begin
                ;; Update member counts
                (if (is-eq (get role member) ROLE-FACULTY)
                    (var-set total-faculty-members (- (var-get total-faculty-members) u1))
                    (if (is-eq (get role member) ROLE-STUDENT)
                        (var-set total-student-members (- (var-get total-student-members) u1))
                        true
                    )
                )

                (map-set members account (merge member { is-active: false }))
                (ok true)
            )
            ERR-NOT-MEMBER
        )
    )
)

;; Create a new proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 1000))
    (proposal-type uint))
    (begin
        (asserts! (not (var-get governance-paused)) ERR-NOT-AUTHORIZED)
        (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
        (asserts! (or
            (is-eq proposal-type PROPOSAL-TYPE-RULE)
            (is-eq proposal-type PROPOSAL-TYPE-POLICY)
            (is-eq proposal-type PROPOSAL-TYPE-AMENDMENT)) ERR-INVALID-PROPOSAL-TYPE)

        (let (
            (proposal-id (var-get proposal-nonce))
        )
            (map-set proposals proposal-id {
                proposer: tx-sender,
                title: title,
                description: description,
                proposal-type: proposal-type,
                current-phase: PHASE-DRAFT,
                created-at: stacks-block-height,
                discussion-end: u0,
                faculty-vote-end: u0,
                student-vote-end: u0,
                faculty-votes-for: u0,
                faculty-votes-against: u0,
                student-votes-for: u0,
                student-votes-against: u0,
                total-voting-power-for: u0,
                total-voting-power-against: u0,
                is-executed: false
            })

            ;; Update proposer stats
            (match (map-get? members tx-sender)
                member
                (map-set members tx-sender
                    (merge member { proposals-created: (+ (get proposals-created member) u1) }))
                true
            )

            (var-set proposal-nonce (+ proposal-id u1))
            (ok proposal-id)
        )
    )
)

;; Endorse a proposal (moves from draft to discussion)
(define-public (endorse-proposal (proposal-id uint))
    (begin
        (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
        (asserts! (is-none (map-get? proposal-endorsements { proposal-id: proposal-id, endorser: tx-sender })) ERR-ALREADY-VOTED)

        (match (map-get? proposals proposal-id)
            proposal
            (begin
                (asserts! (is-eq (get current-phase proposal) PHASE-DRAFT) ERR-INVALID-PHASE)

                (map-set proposal-endorsements { proposal-id: proposal-id, endorser: tx-sender } true)

                (let (
                    (current-endorsements (default-to u0 (map-get? endorsement-counts proposal-id)))
                    (new-endorsements (+ current-endorsements u1))
                    (endorsement-threshold u3) ;; Need 3 endorsements to move to discussion
                )
                    (map-set endorsement-counts proposal-id new-endorsements)

                    ;; If enough endorsements, move to discussion phase
                    (if (>= new-endorsements endorsement-threshold)
                        (map-set proposals proposal-id
                            (merge proposal {
                                current-phase: PHASE-DISCUSSION,
                                discussion-end: (+ stacks-block-height DISCUSSION-DURATION)
                            }))
                        true
                    )
                    (ok new-endorsements)
                )
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Move proposal to faculty voting phase (after discussion)
(define-public (start-faculty-voting (proposal-id uint))
    (begin
        (asserts! (or (is-contract-owner) (is-admin tx-sender) (is-faculty tx-sender)) ERR-NOT-AUTHORIZED)

        (match (map-get? proposals proposal-id)
            proposal
            (begin
                (asserts! (is-eq (get current-phase proposal) PHASE-DISCUSSION) ERR-INVALID-PHASE)
                (asserts! (>= stacks-block-height (get discussion-end proposal)) ERR-INVALID-PHASE)

                (map-set proposals proposal-id
                    (merge proposal {
                        current-phase: PHASE-FACULTY-VOTE,
                        faculty-vote-end: (+ stacks-block-height VOTING-DURATION)
                    }))
                (ok true)
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Cast vote (faculty during faculty phase, students during student phase)
(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (begin
        (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)

        (match (map-get? proposals proposal-id)
            proposal
            (let (
                (current-phase (get current-phase proposal))
                (voter-power (get-voting-power tx-sender))
            )
                ;; Validate phase and voter eligibility
                (asserts! (or
                    (and (is-eq current-phase PHASE-FACULTY-VOTE) (is-faculty tx-sender))
                    (and (is-eq current-phase PHASE-STUDENT-VOTE) (is-student tx-sender))
                    (and (is-eq current-phase PHASE-FINAL-APPROVAL) (is-admin tx-sender))
                ) ERR-INVALID-PHASE)

                ;; Check voting period hasn't ended
                (asserts! (or
                    (and (is-eq current-phase PHASE-FACULTY-VOTE)
                         (<= stacks-block-height (get faculty-vote-end proposal)))
                    (and (is-eq current-phase PHASE-STUDENT-VOTE)
                         (<= stacks-block-height (get student-vote-end proposal)))
                    (is-eq current-phase PHASE-FINAL-APPROVAL)
                ) ERR-VOTING-CLOSED)

                ;; Record the vote
                (map-set votes { proposal-id: proposal-id, voter: tx-sender } {
                    vote: vote-for,
                    voting-power: voter-power,
                    voted-at: stacks-block-height,
                    phase-voted: current-phase
                })

                ;; Update proposal vote counts
                (if (is-eq current-phase PHASE-FACULTY-VOTE)
                    (if vote-for
                        (map-set proposals proposal-id
                            (merge proposal {
                                faculty-votes-for: (+ (get faculty-votes-for proposal) u1),
                                total-voting-power-for: (+ (get total-voting-power-for proposal) voter-power)
                            }))
                        (map-set proposals proposal-id
                            (merge proposal {
                                faculty-votes-against: (+ (get faculty-votes-against proposal) u1),
                                total-voting-power-against: (+ (get total-voting-power-against proposal) voter-power)
                            }))
                    )
                    (if (is-eq current-phase PHASE-STUDENT-VOTE)
                        (if vote-for
                            (map-set proposals proposal-id
                                (merge proposal {
                                    student-votes-for: (+ (get student-votes-for proposal) u1),
                                    total-voting-power-for: (+ (get total-voting-power-for proposal) voter-power)
                                }))
                            (map-set proposals proposal-id
                                (merge proposal {
                                    student-votes-against: (+ (get student-votes-against proposal) u1),
                                    total-voting-power-against: (+ (get total-voting-power-against proposal) voter-power)
                                }))
                        )
                        true
                    )
                )

                ;; Update voter stats
                (match (map-get? members tx-sender)
                    member
                    (map-set members tx-sender
                        (merge member { votes-cast: (+ (get votes-cast member) u1) }))
                    true
                )

                (ok true)
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; End faculty voting and start student voting
(define-public (end-faculty-voting (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (begin
            (asserts! (is-eq (get current-phase proposal) PHASE-FACULTY-VOTE) ERR-INVALID-PHASE)
            (asserts! (>= stacks-block-height (get faculty-vote-end proposal)) ERR-VOTING-CLOSED)

            ;; Check if faculty approved
            (if (and
                    (check-quorum proposal-id PHASE-FACULTY-VOTE)
                    (check-approval-threshold (get faculty-votes-for proposal) (get faculty-votes-against proposal)))
                ;; Move to student voting
                (begin
                    (map-set proposals proposal-id
                        (merge proposal {
                            current-phase: PHASE-STUDENT-VOTE,
                            student-vote-end: (+ stacks-block-height VOTING-DURATION)
                        }))
                    (ok true)
                )
                ;; Reject proposal
                (begin
                    (map-set proposals proposal-id
                        (merge proposal { current-phase: PHASE-REJECTED }))
                    (ok false)
                )
            )
        )
        ERR-PROPOSAL-NOT-FOUND
    )
)

;; End student voting and move to final approval
(define-public (end-student-voting (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (begin
            (asserts! (is-eq (get current-phase proposal) PHASE-STUDENT-VOTE) ERR-INVALID-PHASE)
            (asserts! (>= stacks-block-height (get student-vote-end proposal)) ERR-VOTING-CLOSED)

            ;; Check if students approved
            (if (and
                    (check-quorum proposal-id PHASE-STUDENT-VOTE)
                    (check-approval-threshold (get student-votes-for proposal) (get student-votes-against proposal)))
                ;; Move to final approval
                (begin
                    (map-set proposals proposal-id
                        (merge proposal { current-phase: PHASE-FINAL-APPROVAL }))
                    (ok true)
                )
                ;; Reject proposal
                (begin
                    (map-set proposals proposal-id
                        (merge proposal { current-phase: PHASE-REJECTED }))
                    (ok false)
                )
            )
        )
        ERR-PROPOSAL-NOT-FOUND
    )
)

;; Final admin approval and execution
(define-public (execute-proposal (proposal-id uint))
    (begin
        (asserts! (or (is-contract-owner) (is-admin tx-sender)) ERR-NOT-AUTHORIZED)

        (match (map-get? proposals proposal-id)
            proposal
            (begin
                (asserts! (is-eq (get current-phase proposal) PHASE-FINAL-APPROVAL) ERR-INVALID-PHASE)
                (asserts! (not (get is-executed proposal)) ERR-INVALID-PHASE)

                (map-set proposals proposal-id
                    (merge proposal {
                        current-phase: PHASE-EXECUTED,
                        is-executed: true
                    }))
                (ok true)
            )
            ERR-PROPOSAL-NOT-FOUND
        )
    )
)

;; Delegate voting power to another member
(define-public (delegate-vote (delegate-to principal))
    (begin
        (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
        (asserts! (is-member delegate-to) ERR-NOT-MEMBER)
        (asserts! (not (is-eq tx-sender delegate-to)) ERR-NOT-AUTHORIZED)

        (map-set delegations tx-sender delegate-to)
        (ok true)
    )
)

;; Remove delegation
(define-public (revoke-delegation)
    (begin
        (asserts! (is-member tx-sender) ERR-NOT-MEMBER)
        (map-delete delegations tx-sender)
        (ok true)
    )
)

;; Pause governance (emergency)
(define-public (pause-governance)
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set governance-paused true)
        (ok true)
    )
)

;; Resume governance
(define-public (resume-governance)
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set governance-paused false)
        (ok true)
    )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; ========================
;; READ-ONLY FUNCTIONS
;; ========================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get member details
(define-read-only (get-member (account principal))
    (map-get? members account)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Check if member has voted on proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

;; Get delegation
(define-read-only (get-delegation (delegator principal))
    (map-get? delegations delegator)
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-nonce)
)

;; Get member counts
(define-read-only (get-member-counts)
    {
        faculty: (var-get total-faculty-members),
        students: (var-get total-student-members)
    }
)

;; Get proposal endorsement count
(define-read-only (get-endorsement-count (proposal-id uint))
    (default-to u0 (map-get? endorsement-counts proposal-id))
)

;; Check if member has endorsed proposal
(define-read-only (has-endorsed (proposal-id uint) (endorser principal))
    (is-some (map-get? proposal-endorsements { proposal-id: proposal-id, endorser: endorser }))
)

;; Get governance status
(define-read-only (is-governance-paused)
    (var-get governance-paused)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Calculate proposal status summary
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (some {
            phase: (get current-phase proposal),
            faculty-approval-rate: (if (> (+ (get faculty-votes-for proposal) (get faculty-votes-against proposal)) u0)
                (/ (* (get faculty-votes-for proposal) u100) (+ (get faculty-votes-for proposal) (get faculty-votes-against proposal)))
                u0),
            student-approval-rate: (if (> (+ (get student-votes-for proposal) (get student-votes-against proposal)) u0)
                (/ (* (get student-votes-for proposal) u100) (+ (get student-votes-for proposal) (get student-votes-against proposal)))
                u0),
            total-voting-power-for: (get total-voting-power-for proposal),
            total-voting-power-against: (get total-voting-power-against proposal),
            is-executed: (get is-executed proposal)
        })
        none
    )
)
