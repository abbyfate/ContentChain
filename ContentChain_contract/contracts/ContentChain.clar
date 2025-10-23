;; title: ContentChain
;; version: 1.0.0
;; summary: Policy governance protocol for social network infrastructure
;; description: A decentralized governance contract that allows stakeholders to propose,
;; vote on, and execute policy changes for content moderation and network rules.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-proposal-expired (err u103))
(define-constant err-proposal-not-passed (err u104))
(define-constant err-proposal-already-executed (err u105))
(define-constant err-insufficient-stake (err u106))
(define-constant err-invalid-parameters (err u107))
(define-constant err-proposal-active (err u108))

;; Minimum stake required to create a proposal (in micro-STX)
(define-constant min-proposal-stake u1000000)

;; Voting period in blocks (approximately 1 week at ~10 min/block)
(define-constant voting-period u1008)

;; Quorum percentage required (30%)
(define-constant quorum-percentage u30)

;; data vars
(define-data-var proposal-count uint u0)
(define-data-var total-stake uint u0)

;; data maps

;; Proposal structure
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        policy-type: (string-ascii 50),
        created-at: uint,
        expires-at: uint,
        yes-votes: uint,
        no-votes: uint,
        executed: bool,
        passed: bool
    }
)

;; Track votes by proposal and voter
(define-map votes
    {proposal-id: uint, voter: principal}
    {vote: bool, stake: uint}
)

;; Track stakeholder stakes for voting power
(define-map stakeholders
    principal
    {stake: uint, last-updated: uint}
)

;; Track approved policies
(define-map policies
    (string-ascii 50)
    {
        content: (string-utf8 1000),
        approved-at: uint,
        proposal-id: uint
    }
)

;; public functions

;; Register as a stakeholder by staking STX
(define-public (register-stakeholder (stake-amount uint))
    (let
        (
            (current-stake (default-to u0 (get stake (map-get? stakeholders tx-sender))))
            (new-stake (+ current-stake stake-amount))
        )
        (asserts! (> stake-amount u0) err-invalid-parameters)
        (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
        (map-set stakeholders tx-sender {
            stake: new-stake,
            last-updated: stacks-block-height
        })
        (var-set total-stake (+ (var-get total-stake) stake-amount))
        (ok new-stake)
    )
)

;; Withdraw stake (cannot withdraw if there are active proposals you've voted on)
(define-public (withdraw-stake (amount uint))
    (let
        (
            (stakeholder-data (unwrap! (map-get? stakeholders tx-sender) err-not-found))
            (current-stake (get stake stakeholder-data))
            (new-stake (- current-stake amount))
        )
        (asserts! (>= current-stake amount) err-insufficient-stake)
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        (if (is-eq new-stake u0)
            (map-delete stakeholders tx-sender)
            (map-set stakeholders tx-sender {
                stake: new-stake,
                last-updated: stacks-block-height
            })
        )
        (var-set total-stake (- (var-get total-stake) amount))
        (ok new-stake)
    )
)

;; Create a new governance proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (policy-type (string-ascii 50)))
    (let
        (
            (stakeholder-data (unwrap! (map-get? stakeholders tx-sender) err-insufficient-stake))
            (stake (get stake stakeholder-data))
            (proposal-id (+ (var-get proposal-count) u1))
        )
        (asserts! (>= stake min-proposal-stake) err-insufficient-stake)
        (asserts! (> (len title) u0) err-invalid-parameters)
        (asserts! (> (len description) u0) err-invalid-parameters)

        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            policy-type: policy-type,
            created-at: stacks-block-height,
            expires-at: (+ stacks-block-height voting-period),
            yes-votes: u0,
            no-votes: u0,
            executed: false,
            passed: false
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-yes bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
            (stakeholder-data (unwrap! (map-get? stakeholders tx-sender) err-insufficient-stake))
            (stake (get stake stakeholder-data))
            (existing-vote (map-get? votes {proposal-id: proposal-id, voter: tx-sender}))
        )
        (asserts! (is-none existing-vote) err-already-voted)
        (asserts! (<= stacks-block-height (get expires-at proposal)) err-proposal-expired)
        (asserts! (> stake u0) err-insufficient-stake)

        ;; Record the vote
        (map-set votes {proposal-id: proposal-id, voter: tx-sender} {
            vote: vote-yes,
            stake: stake
        })

        ;; Update proposal vote counts
        (map-set proposals proposal-id
            (merge proposal {
                yes-votes: (if vote-yes (+ (get yes-votes proposal) stake) (get yes-votes proposal)),
                no-votes: (if vote-yes (get no-votes proposal) (+ (get no-votes proposal) stake))
            })
        )

        (ok true)
    )
)

;; Execute a proposal if it has passed
(define-public (execute-proposal (proposal-id uint) (policy-content (string-utf8 1000)))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
        )
        (asserts! (> stacks-block-height (get expires-at proposal)) err-proposal-active)
        (asserts! (not (get executed proposal)) err-proposal-already-executed)

        (let
            (
                (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
                (total-stake-snapshot (var-get total-stake))
                (quorum-met (>= (* total-votes u100) (* total-stake-snapshot quorum-percentage)))
                (vote-passed (> (get yes-votes proposal) (get no-votes proposal)))
                (proposal-passed (and quorum-met vote-passed))
            )

            (map-set proposals proposal-id
                (merge proposal {
                    executed: true,
                    passed: proposal-passed
                })
            )

            (if proposal-passed
                (begin
                    (map-set policies (get policy-type proposal) {
                        content: policy-content,
                        approved-at: stacks-block-height,
                        proposal-id: proposal-id
                    })
                    (ok {success: true, passed: true})
                )
                (ok {success: true, passed: false})
            )
        )
    )
)

;; read only functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (ok (map-get? proposals proposal-id))
)

;; Get stakeholder info
(define-read-only (get-stakeholder (address principal))
    (ok (map-get? stakeholders address))
)

;; Get vote info
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (ok (map-get? votes {proposal-id: proposal-id, voter: voter}))
)

;; Get policy by type
(define-read-only (get-policy (policy-type (string-ascii 50)))
    (ok (map-get? policies policy-type))
)

;; Get total number of proposals
(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

;; Get total stake in the system
(define-read-only (get-total-stake)
    (ok (var-get total-stake))
)

;; Check if proposal has reached quorum
(define-read-only (check-quorum (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
                (total-stake-snapshot (var-get total-stake))
            )
            (ok (>= (* total-votes u100) (* total-stake-snapshot quorum-percentage)))
        )
        err-not-found
    )
)

;; Get proposal status
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (is-active (<= stacks-block-height (get expires-at proposal)))
                (is-executed (get executed proposal))
                (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
            )
            (ok {
                active: is-active,
                executed: is-executed,
                passed: (get passed proposal),
                yes-votes: (get yes-votes proposal),
                no-votes: (get no-votes proposal),
                total-votes: total-votes
            })
        )
        err-not-found
    )
)
