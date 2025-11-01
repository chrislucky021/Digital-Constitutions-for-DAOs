(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u101))
(define-constant ERR_PROPOSAL_EXPIRED (err u102))
(define-constant ERR_PROPOSAL_NOT_ACTIVE (err u103))
(define-constant ERR_ALREADY_VOTED (err u104))
(define-constant ERR_INSUFFICIENT_VOTES (err u105))
(define-constant ERR_ARTICLE_NOT_FOUND (err u106))
(define-constant ERR_INVALID_VOTING_PERIOD (err u107))
(define-constant ERR_CANNOT_DELEGATE_TO_SELF (err u200))
(define-constant ERR_DELEGATE_NOT_MEMBER (err u201))
(define-constant ERR_NO_DELEGATION_FOUND (err u202))

(define-constant ERR_PROPOSAL_ALREADY_EXPIRED (err u108))
(define-constant ERR_EXTENSION_LIMIT_REACHED (err u109))
(define-constant ERR_CLEANUP_REWARD_INSUFFICIENT (err u110))

(define-constant ERR_REPUTATION_CALCULATION (err u300))
(define-constant REPUTATION_DECAY_RATE u5)
(define-constant PARTICIPATION_BONUS u10)
(define-constant WINNING_VOTE_BONUS u15)
(define-constant PROPOSAL_CREATION_BONUS u20)

(define-constant ERR_SPONSOR_NOT_FOUND (err u400))
(define-constant ERR_ALREADY_SPONSORED (err u401))
(define-constant ERR_CANNOT_SPONSOR_OWN (err u402))
(define-constant ERR_INSUFFICIENT_SPONSORS (err u403))
(define-constant MIN_SPONSORS_REQUIRED u2)

(define-data-var cleanup-reward uint u50)
(define-data-var max-proposal-extensions uint u2)
(define-data-var extension-period uint u720)


(define-data-var next-proposal-id uint u1)
(define-data-var next-article-id uint u1)
(define-data-var min-votes-required uint u3)
(define-data-var voting-period uint u1440)

(define-map constitution-articles
  { article-id: uint }
  {
    title: (string-ascii 100),
    content: (string-ascii 500),
    created-at: uint,
    created-by: principal,
    active: bool
  }
)

(define-map dao-members
  { member: principal }
  {
    joined-at: uint,
    voting-power: uint,
    active: bool
  }
)

(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    proposal-type: (string-ascii 20),
    target-article-id: (optional uint),
    new-title: (optional (string-ascii 100)),
    new-content: (optional (string-ascii 500)),
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    expires-at: uint,
    executed: bool,
    active: bool
  }
)

(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool,
    voting-power: uint,
    voted-at: uint
  }
)

(define-public (join-dao)
  (let ((member-data (map-get? dao-members { member: tx-sender })))
    (if (is-some member-data)
      (ok false)
      (begin
        (map-set dao-members
          { member: tx-sender }
          {
            joined-at: stacks-block-height,
            voting-power: u1,
            active: true
          }
        )
        (ok true)
      )
    )
  )
)

(define-public (add-constitution-article (title (string-ascii 100)) (content (string-ascii 500)))
  (let ((article-id (var-get next-article-id)))
    (asserts! (is-dao-member tx-sender) ERR_NOT_AUTHORIZED)
    (map-set constitution-articles
      { article-id: article-id }
      {
        title: title,
        content: content,
        created-at: stacks-block-height,
        created-by: tx-sender,
        active: true
      }
    )
    (var-set next-article-id (+ article-id u1))
    (ok article-id)
  )
)

(define-public (propose-amendment (target-article-id uint) (new-title (string-ascii 100)) (new-content (string-ascii 500)))
  (let ((proposal-id (var-get next-proposal-id))
        (expires-at (+ stacks-block-height (var-get voting-period))))
    (asserts! (is-dao-member tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (is-some (map-get? constitution-articles { article-id: target-article-id })) ERR_ARTICLE_NOT_FOUND)
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        proposal-type: "amendment",
        target-article-id: (some target-article-id),
        new-title: (some new-title),
        new-content: (some new-content),
        votes-for: u0,
        votes-against: u0,
        created-at: stacks-block-height,
        expires-at: expires-at,
        executed: false,
        active: true
      }
    )
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (propose-new-article (title (string-ascii 100)) (content (string-ascii 500)))
  (let ((proposal-id (var-get next-proposal-id))
        (expires-at (+ stacks-block-height (var-get voting-period))))
    (asserts! (is-dao-member tx-sender) ERR_NOT_AUTHORIZED)
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        proposal-type: "new-article",
        target-article-id: none,
        new-title: (some title),
        new-content: (some content),
        votes-for: u0,
        votes-against: u0,
        created-at: stacks-block-height,
        expires-at: expires-at,
        executed: false,
        active: true
      }
    )
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        (member-data (unwrap! (map-get? dao-members { member: tx-sender }) ERR_NOT_AUTHORIZED))
        (voting-power (get voting-power member-data)))
    (asserts! (get active proposal) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (<= stacks-block-height (get expires-at proposal)) ERR_PROPOSAL_EXPIRED)
    (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    (map-set proposal-votes
      { proposal-id: proposal-id, voter: tx-sender }
      {
        vote: vote-for,
        voting-power: voting-power,
        voted-at: stacks-block-height
      }
    )
    (if vote-for
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) })
      )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })
      )
    )
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND)))
    (asserts! (get active proposal) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (>= (get votes-for proposal) (var-get min-votes-required)) ERR_INSUFFICIENT_VOTES)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_INSUFFICIENT_VOTES)
    (if (is-eq (get proposal-type proposal) "amendment")
      (execute-amendment proposal)
      (execute-new-article proposal)
    )
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { executed: true, active: false })
    )
    (ok true)
  )
)

(define-private (execute-amendment (proposal { proposer: principal, proposal-type: (string-ascii 20), target-article-id: (optional uint), new-title: (optional (string-ascii 100)), new-content: (optional (string-ascii 500)), votes-for: uint, votes-against: uint, created-at: uint, expires-at: uint, executed: bool, active: bool }))
  (let ((target-id (unwrap-panic (get target-article-id proposal)))
        (article (unwrap-panic (map-get? constitution-articles { article-id: target-id }))))
    (map-set constitution-articles
      { article-id: target-id }
      {
        title: (unwrap-panic (get new-title proposal)),
        content: (unwrap-panic (get new-content proposal)),
        created-at: (get created-at article),
        created-by: (get created-by article),
        active: true
      }
    )
    true
  )
)

(define-private (execute-new-article (proposal { proposer: principal, proposal-type: (string-ascii 20), target-article-id: (optional uint), new-title: (optional (string-ascii 100)), new-content: (optional (string-ascii 500)), votes-for: uint, votes-against: uint, created-at: uint, expires-at: uint, executed: bool, active: bool }))
  (let ((article-id (var-get next-article-id)))
    (map-set constitution-articles
      { article-id: article-id }
      {
        title: (unwrap-panic (get new-title proposal)),
        content: (unwrap-panic (get new-content proposal)),
        created-at: stacks-block-height,
        created-by: (get proposer proposal),
        active: true
      }
    )
    (var-set next-article-id (+ article-id u1))
    true
  )
)

(define-public (update-voting-parameters (new-min-votes uint) (new-voting-period uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> new-voting-period u0) ERR_INVALID_VOTING_PERIOD)
    (var-set min-votes-required new-min-votes)
    (var-set voting-period new-voting-period)
    (ok true)
  )
)

(define-public (update-member-voting-power (member principal) (new-power uint))
  (let ((member-data (unwrap! (map-get? dao-members { member: member }) ERR_NOT_AUTHORIZED)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (map-set dao-members
      { member: member }
      (merge member-data { voting-power: new-power })
    )
    (ok true)
  )
)

(define-read-only (get-constitution-article (article-id uint))
  (map-get? constitution-articles { article-id: article-id })
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-member-info (member principal))
  (map-get? dao-members { member: member })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (is-dao-member (member principal))
  (match (map-get? dao-members { member: member })
    member-data (get active member-data)
    false
  )
)

(define-read-only (get-voting-parameters)
  {
    min-votes-required: (var-get min-votes-required),
    voting-period: (var-get voting-period),
    next-proposal-id: (var-get next-proposal-id),
    next-article-id: (var-get next-article-id)
  }
)



(define-map member-delegations
  { delegator: principal }
  { delegate: principal, delegated-at: uint }
)

(define-map delegation-power
  { delegate: principal }
  { total-delegated-power: uint }
)

(define-public (delegate-voting-power (delegate principal))
  (let ((delegator-data (unwrap! (map-get? dao-members { member: tx-sender }) ERR_NOT_AUTHORIZED))
        (delegate-data (unwrap! (map-get? dao-members { member: delegate }) ERR_DELEGATE_NOT_MEMBER))
        (delegator-power (get voting-power delegator-data))
        (current-delegation-power (default-to { total-delegated-power: u0 } 
          (map-get? delegation-power { delegate: delegate }))))
    (asserts! (not (is-eq tx-sender delegate)) ERR_CANNOT_DELEGATE_TO_SELF)
    (asserts! (get active delegate-data) ERR_DELEGATE_NOT_MEMBER)
    (match (map-get? member-delegations { delegator: tx-sender })
      existing-delegation 
        (let ((old-delegate (get delegate existing-delegation))
              (old-delegate-power (default-to { total-delegated-power: u0 }
                (map-get? delegation-power { delegate: old-delegate }))))
          (map-set delegation-power 
            { delegate: old-delegate }
            { total-delegated-power: (- (get total-delegated-power old-delegate-power) delegator-power) })
          true)
      true)
    (map-set member-delegations
      { delegator: tx-sender }
      { delegate: delegate, delegated-at: stacks-block-height })
    (map-set delegation-power
      { delegate: delegate }
      { total-delegated-power: (+ (get total-delegated-power current-delegation-power) delegator-power) })
    (ok true)
  )
)

(define-public (undelegate-voting-power)
  (let ((delegation (unwrap! (map-get? member-delegations { delegator: tx-sender }) ERR_NO_DELEGATION_FOUND))
        (delegate (get delegate delegation))
        (delegator-data (unwrap! (map-get? dao-members { member: tx-sender }) ERR_NOT_AUTHORIZED))
        (delegator-power (get voting-power delegator-data))
        (delegate-power (default-to { total-delegated-power: u0 }
          (map-get? delegation-power { delegate: delegate }))))
    (map-delete member-delegations { delegator: tx-sender })
    (map-set delegation-power
      { delegate: delegate }
      { total-delegated-power: (- (get total-delegated-power delegate-power) delegator-power) })
    (ok true)
  )
)

(define-read-only (get-delegation (delegator principal))
  (map-get? member-delegations { delegator: delegator })
)

(define-read-only (get-total-delegated-power (delegate principal))
  (default-to u0 (get total-delegated-power 
    (map-get? delegation-power { delegate: delegate })))
)

(define-read-only (get-effective-voting-power (member principal))
  (let ((member-data (map-get? dao-members { member: member })))
    (match member-data
      data (+ (get voting-power data) (get-total-delegated-power member))
      u0)
  )
)

(define-map proposal-extensions
  { proposal-id: uint }
  { extensions-used: uint, last-extended-at: uint }
)

(define-map cleanup-stats
  { cleaner: principal }
  { total-cleanups: uint, last-cleanup-at: uint }
)

(define-public (cleanup-expired-proposal (proposal-id uint))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        (cleaner-stats (default-to { total-cleanups: u0, last-cleanup-at: u0 }
          (map-get? cleanup-stats { cleaner: tx-sender }))))
    (asserts! (is-dao-member tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (> stacks-block-height (get expires-at proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (get active proposal) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { active: false })
    )
    (map-set cleanup-stats
      { cleaner: tx-sender }
      { 
        total-cleanups: (+ (get total-cleanups cleaner-stats) u1),
        last-cleanup-at: stacks-block-height 
      })
    (ok (var-get cleanup-reward))
  )
)

(define-public (extend-proposal (proposal-id uint))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        (extensions (default-to { extensions-used: u0, last-extended-at: u0 }
          (map-get? proposal-extensions { proposal-id: proposal-id })))
        (new-expires-at (+ (get expires-at proposal) (var-get extension-period))))
    (asserts! (is-dao-member tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (get active proposal) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (<= stacks-block-height (get expires-at proposal)) ERR_PROPOSAL_ALREADY_EXPIRED)
    (asserts! (< (get extensions-used extensions) (var-get max-proposal-extensions)) ERR_EXTENSION_LIMIT_REACHED)
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { expires-at: new-expires-at })
    )
    (map-set proposal-extensions
      { proposal-id: proposal-id }
      {
        extensions-used: (+ (get extensions-used extensions) u1),
        last-extended-at: stacks-block-height
      })
    (ok new-expires-at)
  )
)

(define-public (update-cleanup-parameters (new-reward uint) (new-max-extensions uint) (new-extension-period uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set cleanup-reward new-reward)
    (var-set max-proposal-extensions new-max-extensions)
    (var-set extension-period new-extension-period)
    (ok true)
  )
)

(define-read-only (get-cleanup-stats (cleaner principal))
  (map-get? cleanup-stats { cleaner: cleaner })
)

(define-read-only (get-proposal-extensions (proposal-id uint))
  (map-get? proposal-extensions { proposal-id: proposal-id })
)

(define-read-only (get-cleanup-parameters)
  {
    cleanup-reward: (var-get cleanup-reward),
    max-proposal-extensions: (var-get max-proposal-extensions),
    extension-period: (var-get extension-period)
  }
)

(define-data-var reputation-update-period uint u1440)

(define-map member-reputation
  { member: principal }
  {
    base-reputation: uint,
    last-updated: uint,
    proposals-created: uint,
    successful-votes: uint,
    total-votes: uint
  }
)

(define-map reputation-history
  { member: principal, period: uint }
  { reputation-score: uint, activity-count: uint }
)

(define-public (update-member-reputation (member principal))
  (let ((member-data (unwrap! (map-get? dao-members { member: member }) ERR_NOT_AUTHORIZED))
        (reputation-data (default-to 
          { base-reputation: u100, last-updated: u0, proposals-created: u0, successful-votes: u0, total-votes: u0 }
          (map-get? member-reputation { member: member })))
        (blocks-since-update (- stacks-block-height (get last-updated reputation-data)))
        (decay-amount (* (/ blocks-since-update (var-get reputation-update-period)) REPUTATION_DECAY_RATE))
        (current-reputation (get base-reputation reputation-data))
        (new-reputation (if (> current-reputation decay-amount) 
          (- current-reputation decay-amount) u0)))
    (asserts! (get active member-data) ERR_NOT_AUTHORIZED)
    (map-set member-reputation
      { member: member }
      (merge reputation-data { 
        base-reputation: new-reputation,
        last-updated: stacks-block-height 
      }))
    (ok new-reputation)
  )
)

(define-public (boost-reputation-for-proposal (member principal))
  (let ((reputation-data (default-to 
          { base-reputation: u100, last-updated: stacks-block-height, proposals-created: u0, successful-votes: u0, total-votes: u0 }
          (map-get? member-reputation { member: member }))))
    (asserts! (is-dao-member member) ERR_NOT_AUTHORIZED)
    (map-set member-reputation
      { member: member }
      {
        base-reputation: (+ (get base-reputation reputation-data) PROPOSAL_CREATION_BONUS),
        last-updated: stacks-block-height,
        proposals-created: (+ (get proposals-created reputation-data) u1),
        successful-votes: (get successful-votes reputation-data),
        total-votes: (get total-votes reputation-data)
      })
    (ok true)
  )
)

(define-public (boost-reputation-for-winning-vote (member principal))
  (let ((reputation-data (default-to 
          { base-reputation: u100, last-updated: stacks-block-height, proposals-created: u0, successful-votes: u0, total-votes: u0 }
          (map-get? member-reputation { member: member }))))
    (asserts! (is-dao-member member) ERR_NOT_AUTHORIZED)
    (map-set member-reputation
      { member: member }
      {
        base-reputation: (+ (get base-reputation reputation-data) WINNING_VOTE_BONUS),
        last-updated: stacks-block-height,
        proposals-created: (get proposals-created reputation-data),
        successful-votes: (+ (get successful-votes reputation-data) u1),
        total-votes: (+ (get total-votes reputation-data) u1)
      })
    (ok true)
  )
)

(define-read-only (get-reputation-based-voting-power (member principal))
  (let ((member-data (map-get? dao-members { member: member }))
        (reputation-data (map-get? member-reputation { member: member })))
    (match member-data
      data (match reputation-data
        rep-data (+ (get voting-power data) (/ (get base-reputation rep-data) u50))
        (get voting-power data))
      u0)
  )
)

(define-read-only (get-member-reputation (member principal))
  (map-get? member-reputation { member: member })
)

(define-read-only (calculate-reputation-multiplier (reputation uint))
  (if (>= reputation u200) u3
    (if (>= reputation u150) u2
      (if (>= reputation u100) u1 u0)))
)


(define-data-var next-snapshot-id uint u1)

(define-map proposal-snapshots
  { snapshot-id: uint }
  {
    proposal-id: uint,
    proposer: principal,
    proposal-type: (string-ascii 20),
    votes-for: uint,
    votes-against: uint,
    snapshot-reason: (string-ascii 30),
    snapshot-block: uint,
    executed-status: bool
  }
)

(define-map snapshot-metadata
  { proposal-id: uint, snapshot-type: (string-ascii 30) }
  { snapshot-id: uint, created-at: uint }
)

(define-public (create-proposal-snapshot 
  (proposal-id uint) 
  (snapshot-reason (string-ascii 30)))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) 
          ERR_PROPOSAL_NOT_FOUND))
        (snapshot-id (var-get next-snapshot-id)))
    (asserts! (is-dao-member tx-sender) ERR_NOT_AUTHORIZED)
    (map-set proposal-snapshots
      { snapshot-id: snapshot-id }
      {
        proposal-id: proposal-id,
        proposer: (get proposer proposal),
        proposal-type: (get proposal-type proposal),
        votes-for: (get votes-for proposal),
        votes-against: (get votes-against proposal),
        snapshot-reason: snapshot-reason,
        snapshot-block: stacks-block-height,
        executed-status: (get executed proposal)
      })
    (map-set snapshot-metadata
      { proposal-id: proposal-id, snapshot-type: snapshot-reason }
      { snapshot-id: snapshot-id, created-at: stacks-block-height })
    (var-set next-snapshot-id (+ snapshot-id u1))
    (ok snapshot-id)
  )
)

(define-read-only (get-proposal-snapshot (snapshot-id uint))
  (map-get? proposal-snapshots { snapshot-id: snapshot-id })
)

(define-read-only (get-snapshot-by-proposal-and-type 
  (proposal-id uint) 
  (snapshot-type (string-ascii 30)))
  (match (map-get? snapshot-metadata 
    { proposal-id: proposal-id, snapshot-type: snapshot-type })
    metadata (map-get? proposal-snapshots 
      { snapshot-id: (get snapshot-id metadata) })
    none)
)

(define-read-only (get-all-snapshot-metadata 
  (proposal-id uint) 
  (snapshot-type (string-ascii 30)))
  (map-get? snapshot-metadata 
    { proposal-id: proposal-id, snapshot-type: snapshot-type })
)

(define-map proposal-sponsors
  { proposal-id: uint, sponsor: principal }
  { sponsored-at: uint, voting-power: uint }
)

(define-map sponsor-counts
  { proposal-id: uint }
  { total-sponsors: uint, total-sponsor-power: uint }
)

(define-map member-sponsor-stats
  { member: principal }
  { total-sponsorships: uint, active-sponsorships: uint }
)

(define-public (sponsor-proposal (proposal-id uint))
  (let ((proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        (member-data (unwrap! (map-get? dao-members { member: tx-sender }) ERR_NOT_AUTHORIZED))
        (voting-power (get voting-power member-data))
        (sponsor-count (default-to { total-sponsors: u0, total-sponsor-power: u0 }
          (map-get? sponsor-counts { proposal-id: proposal-id })))
        (member-stats (default-to { total-sponsorships: u0, active-sponsorships: u0 }
          (map-get? member-sponsor-stats { member: tx-sender }))))
    (asserts! (is-eq (is-some (map-get? proposal-sponsors 
      { proposal-id: proposal-id, sponsor: tx-sender })) false) ERR_ALREADY_SPONSORED)
    (asserts! (not (is-eq tx-sender (get proposer proposal))) ERR_CANNOT_SPONSOR_OWN)
    (asserts! (get active proposal) ERR_PROPOSAL_NOT_ACTIVE)
    (map-set proposal-sponsors
      { proposal-id: proposal-id, sponsor: tx-sender }
      { sponsored-at: stacks-block-height, voting-power: voting-power })
    (map-set sponsor-counts
      { proposal-id: proposal-id }
      { 
        total-sponsors: (+ (get total-sponsors sponsor-count) u1),
        total-sponsor-power: (+ (get total-sponsor-power sponsor-count) voting-power)
      })
    (map-set member-sponsor-stats
      { member: tx-sender }
      {
        total-sponsorships: (+ (get total-sponsorships member-stats) u1),
        active-sponsorships: (+ (get active-sponsorships member-stats) u1)
      })
    (ok true)
  )
)

(define-public (withdraw-sponsorship (proposal-id uint))
  (let ((sponsor-record (unwrap! (map-get? proposal-sponsors 
          { proposal-id: proposal-id, sponsor: tx-sender }) ERR_SPONSOR_NOT_FOUND))
        (voting-power (get voting-power sponsor-record))
        (sponsor-count (unwrap! (map-get? sponsor-counts { proposal-id: proposal-id }) 
          ERR_PROPOSAL_NOT_FOUND))
        (member-stats (unwrap! (map-get? member-sponsor-stats { member: tx-sender })
          ERR_NOT_AUTHORIZED)))
    (map-delete proposal-sponsors { proposal-id: proposal-id, sponsor: tx-sender })
    (map-set sponsor-counts
      { proposal-id: proposal-id }
      {
        total-sponsors: (- (get total-sponsors sponsor-count) u1),
        total-sponsor-power: (- (get total-sponsor-power sponsor-count) voting-power)
      })
    (map-set member-sponsor-stats
      { member: tx-sender }
      {
        total-sponsorships: (get total-sponsorships member-stats),
        active-sponsorships: (- (get active-sponsorships member-stats) u1)
      })
    (ok true)
  )
)

(define-read-only (get-proposal-sponsors (proposal-id uint))
  (map-get? sponsor-counts { proposal-id: proposal-id })
)

(define-read-only (get-sponsor-info (proposal-id uint) (sponsor principal))
  (map-get? proposal-sponsors { proposal-id: proposal-id, sponsor: sponsor })
)

(define-read-only (get-member-sponsor-stats (member principal))
  (map-get? member-sponsor-stats { member: member })
)

(define-read-only (is-proposal-sponsored (proposal-id uint) (sponsor principal))
  (is-some (map-get? proposal-sponsors { proposal-id: proposal-id, sponsor: sponsor }))
)

(define-read-only (has-sufficient-sponsors (proposal-id uint))
  (match (map-get? sponsor-counts { proposal-id: proposal-id })
    count-data (>= (get total-sponsors count-data) MIN_SPONSORS_REQUIRED)
    false)
)