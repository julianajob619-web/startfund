;; StartFund - Investor Registry Contract
;; KYC verification, portfolio tracking, and dividend distribution

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_INVALID_DATA (err u202))
(define-constant ERR_ALREADY_REGISTERED (err u203))
(define-constant ERR_KYC_NOT_COMPLETED (err u204))
(define-constant ERR_INSUFFICIENT_TOKENS (err u205))
(define-constant ERR_NO_DIVIDENDS (err u206))
(define-constant ERR_ALREADY_CLAIMED (err u207))
(define-constant ERR_INVALID_VOTE (err u208))
(define-constant ERR_VOTING_ENDED (err u209))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u210))

;; KYC and Compliance Parameters
(define-constant KYC_FEE u50000000)              ;; 50 STX KYC verification fee
(define-constant MIN_INVESTMENT_REGULAR u100000) ;; 0.1 STX minimum for regular investors
(define-constant MIN_INVESTMENT_ACCREDITED u1000000) ;; 1 STX minimum for accredited investors
(define-constant MAX_INVESTMENT_REGULAR u10000000000) ;; 10,000 STX max for regular investors
(define-constant MAX_INVESTMENT_ACCREDITED u100000000000) ;; 100,000 STX max for accredited
(define-constant ANNUAL_FEE_PERCENT u100)        ;; 1% annual management fee

;; Data Variables
(define-data-var total-investors uint u0)
(define-data-var total-kyc-verified uint u0)
(define-data-var total-dividends-distributed uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Data Maps
;; Investor profiles
(define-map investors
    principal
    {
        name: (string-utf8 100),
        email: (string-utf8 100),
        kyc-verified: bool,
        accredited-investor: bool,
        total-invested: uint,
        active-investments: uint,
        total-dividends: uint,
        registration-date: uint,
        last-activity: uint,
        bio: (string-utf8 300),
        investment-focus: (string-utf8 200),
        risk-tolerance: (string-ascii 20)
    }
)

;; KYC verification data
(define-map kyc-verifications
    principal
    {
        verification-id: (string-ascii 64),
        verification-date: uint,
        verified-by: principal,
        verification-data: (string-utf8 500),
        expiry-date: uint,
        documents-verified: bool,
        risk-assessment: (string-ascii 20)
    }
)

;; Investment portfolio tracking
(define-map investment-portfolios
    principal
    {
        total-investments: uint,
        total-equity-tokens: uint,
        active-campaigns: uint,
        portfolio-value: uint,
        last-updated: uint,
        diversification-score: uint
    }
)

;; Dividend tracking by campaign and investor
(define-map dividend-records
    {campaign-id: uint, investor: principal}
    {
        total-dividends: uint,
        last-distribution: uint,
        claimed-amount: uint,
        pending-amount: uint,
        distribution-count: uint
    }
)

;; Campaign dividend pools
(define-map campaign-dividend-pools
    uint
    {
        campaign-id: uint,
        total-pool: uint,
        distributed-amount: uint,
        distribution-date: uint,
        tokens-eligible: uint,
        distribution-rate: uint
    }
)

;; Governance proposals
(define-map governance-proposals
    uint
    {
        id: uint,
        campaign-id: uint,
        proposer: principal,
        title: (string-utf8 100),
        description: (string-utf8 500),
        proposal-type: (string-ascii 30),
        votes-for: uint,
        votes-against: uint,
        total-votes: uint,
        voting-deadline: uint,
        executed: bool,
        passed: bool
    }
)

;; Governance votes
(define-map governance-votes
    {proposal-id: uint, voter: principal}
    {
        vote-for: bool,
        voting-power: uint,
        voted-at: uint
    }
)

;; Investor communications
(define-map investor-messages
    {investor: principal, message-id: uint}
    {
        from: principal,
        subject: (string-utf8 100),
        content: (string-utf8 1000),
        sent-at: uint,
        read: bool,
        message-type: (string-ascii 20)
    }
)

;; Private Functions

;; Calculate dividend share based on equity tokens
(define-private (calculate-dividend-share (campaign-id uint) (investor principal) (total-dividend-pool uint))
    (let 
        (
            (portfolio (default-to 
                {total-investments: u0, total-equity-tokens: u0, active-campaigns: u0, 
                 portfolio-value: u0, last-updated: u0, diversification-score: u0}
                (map-get? investment-portfolios investor)
            ))
            (dividend-pool (map-get? campaign-dividend-pools campaign-id))
        )
        (match dividend-pool
            pool-info 
                (if (> (get tokens-eligible pool-info) u0)
                    (/ (* total-dividend-pool (get total-equity-tokens portfolio)) (get tokens-eligible pool-info))
                    u0
                )
            u0
        )
    )
)

;; Update investor portfolio
(define-private (update-investor-portfolio (investor principal) (campaign-id uint) (tokens uint) (investment-amount uint))
    (let 
        (
            (current-portfolio (default-to 
                {total-investments: u0, total-equity-tokens: u0, active-campaigns: u0, 
                 portfolio-value: u0, last-updated: u0, diversification-score: u0}
                (map-get? investment-portfolios investor)
            ))
        )
        (map-set investment-portfolios investor 
            (merge current-portfolio 
                {
                    total-investments: (+ (get total-investments current-portfolio) investment-amount),
                    total-equity-tokens: (+ (get total-equity-tokens current-portfolio) tokens),
                    active-campaigns: (+ (get active-campaigns current-portfolio) u1),
                    portfolio-value: (+ (get portfolio-value current-portfolio) investment-amount),
                    last-updated: stacks-block-height
                }
            )
        )
    )
)

;; Send message to investor
(define-private (send-investor-message (investor principal) (from principal) (subject (string-utf8 100)) (content (string-utf8 1000)) (msg-type (string-ascii 20)))
    (let 
        (
            (message-id stacks-block-height) ;; Simple message ID based on block height
        )
        (map-set investor-messages 
            {investor: investor, message-id: message-id}
            {
                from: from,
                subject: subject,
                content: content,
                sent-at: stacks-block-height,
                read: false,
                message-type: msg-type
            }
        )
    )
)

;; Public Functions

;; Register as investor
(define-public (register-investor (name (string-utf8 100)) (email (string-utf8 100)))
    (begin
        ;; Validation
        (asserts! (> (len name) u0) ERR_INVALID_DATA)
        (asserts! (> (len email) u0) ERR_INVALID_DATA)
        (asserts! (is-none (map-get? investors tx-sender)) ERR_ALREADY_REGISTERED)
        
        ;; Register investor
        (map-set investors tx-sender 
            {
                name: name,
                email: email,
                kyc-verified: false,
                accredited-investor: false,
                total-invested: u0,
                active-investments: u0,
                total-dividends: u0,
                registration-date: stacks-block-height,
                last-activity: stacks-block-height,
                bio: u"",
                investment-focus: u"",
                risk-tolerance: "moderate"
            }
        )
        
        ;; Initialize portfolio
        (map-set investment-portfolios tx-sender 
            {
                total-investments: u0,
                total-equity-tokens: u0,
                active-campaigns: u0,
                portfolio-value: u0,
                last-updated: stacks-block-height,
                diversification-score: u0
            }
        )
        
        ;; Update counter
        (var-set total-investors (+ (var-get total-investors) u1))
        
        (ok true)
    )
)

;; Complete KYC verification
(define-public (complete-kyc 
    (investor principal)
    (verification-id (string-ascii 64))
    (verification-data (string-utf8 500))
    (accredited bool)
)
    (let 
        (
            (investor-data (unwrap! (map-get? investors investor) ERR_NOT_FOUND))
        )
        ;; Only admin or authorized verifiers can complete KYC
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
        
        ;; Update investor KYC status
        (map-set investors investor 
            (merge investor-data 
                {
                    kyc-verified: true,
                    accredited-investor: accredited,
                    last-activity: stacks-block-height
                }
            )
        )
        
        ;; Store KYC verification details
        (map-set kyc-verifications investor 
            {
                verification-id: verification-id,
                verification-date: stacks-block-height,
                verified-by: tx-sender,
                verification-data: verification-data,
                expiry-date: (+ stacks-block-height u52560), ;; 1 year expiry
                documents-verified: true,
                risk-assessment: "low"
            }
        )
        
        ;; Update KYC counter
        (var-set total-kyc-verified (+ (var-get total-kyc-verified) u1))
        
        ;; Send confirmation message
        (send-investor-message investor tx-sender u"KYC Verification Complete" u"Your KYC verification has been successfully completed." "system")
        
        (ok true)
    )
)

;; Update investor profile
(define-public (update-investor-profile 
    (bio (string-utf8 300)) 
    (investment-focus (string-utf8 200))
    (risk-tolerance (string-ascii 20))
)
    (let 
        (
            (investor-data (unwrap! (map-get? investors tx-sender) ERR_NOT_FOUND))
        )
        (map-set investors tx-sender 
            (merge investor-data 
                {
                    bio: bio,
                    investment-focus: investment-focus,
                    risk-tolerance: risk-tolerance,
                    last-activity: stacks-block-height
                }
            )
        )
        
        (ok true)
    )
)

;; Distribute dividends to campaign investors
(define-public (distribute-dividends (campaign-id uint) (total-dividend-amount uint))
    (begin
        ;; Only startup or admin can distribute dividends
        ;; In a real implementation, this would verify the caller is the startup from the campaign
        
        ;; Create dividend pool
        (map-set campaign-dividend-pools campaign-id 
            {
                campaign-id: campaign-id,
                total-pool: total-dividend-amount,
                distributed-amount: u0,
                distribution-date: stacks-block-height,
                tokens-eligible: u0, ;; Would be calculated from campaign data
                distribution-rate: u0
            }
        )
        
        ;; Update global dividend tracking
        (var-set total-dividends-distributed (+ (var-get total-dividends-distributed) total-dividend-amount))
        
        (ok true)
    )
)

;; Claim pending dividends
(define-public (claim-dividends (campaign-id uint))
    (let 
        (
            (investor-data (unwrap! (map-get? investors tx-sender) ERR_NOT_FOUND))
            (dividend-record (default-to 
                {total-dividends: u0, last-distribution: u0, claimed-amount: u0, 
                 pending-amount: u0, distribution-count: u0}
                (map-get? dividend-records {campaign-id: campaign-id, investor: tx-sender})
            ))
            (pending-amount (get pending-amount dividend-record))
        )
        ;; Validation
        (asserts! (get kyc-verified investor-data) ERR_KYC_NOT_COMPLETED)
        (asserts! (> pending-amount u0) ERR_NO_DIVIDENDS)
        
        ;; Transfer dividends (simplified - in real implementation would transfer STX)
        
        ;; Update dividend record
        (map-set dividend-records 
            {campaign-id: campaign-id, investor: tx-sender}
            (merge dividend-record 
                {
                    claimed-amount: (+ (get claimed-amount dividend-record) pending-amount),
                    pending-amount: u0,
                    last-distribution: stacks-block-height
                }
            )
        )
        
        ;; Update investor total dividends
        (map-set investors tx-sender 
            (merge investor-data 
                {
                    total-dividends: (+ (get total-dividends investor-data) pending-amount),
                    last-activity: stacks-block-height
                }
            )
        )
        
        (ok pending-amount)
    )
)

;; Create governance proposal
(define-public (create-governance-proposal 
    (campaign-id uint)
    (title (string-utf8 100))
    (description (string-utf8 500))
    (proposal-type (string-ascii 30))
    (voting-period-hours uint)
)
    (let 
        (
            (proposal-id (+ (var-get proposal-counter) u1))
            (investor-data (unwrap! (map-get? investors tx-sender) ERR_NOT_FOUND))
            (voting-deadline (+ stacks-block-height (* voting-period-hours u6)))
        )
        ;; Validation
        (asserts! (get kyc-verified investor-data) ERR_KYC_NOT_COMPLETED)
        (asserts! (> (len title) u0) ERR_INVALID_DATA)
        (asserts! (> (len description) u0) ERR_INVALID_DATA)
        
        ;; Create proposal
        (map-set governance-proposals proposal-id 
            {
                id: proposal-id,
                campaign-id: campaign-id,
                proposer: tx-sender,
                title: title,
                description: description,
                proposal-type: proposal-type,
                votes-for: u0,
                votes-against: u0,
                total-votes: u0,
                voting-deadline: voting-deadline,
                executed: false,
                passed: false
            }
        )
        
        ;; Update counter
        (var-set proposal-counter proposal-id)
        
        (ok proposal-id)
    )
)

;; Vote on governance proposal
(define-public (vote-on-governance-proposal (proposal-id uint) (vote-for bool))
    (let 
        (
            (proposal (unwrap! (map-get? governance-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
            (investor-data (unwrap! (map-get? investors tx-sender) ERR_NOT_FOUND))
            (portfolio (default-to 
                {total-investments: u0, total-equity-tokens: u0, active-campaigns: u0, 
                 portfolio-value: u0, last-updated: u0, diversification-score: u0}
                (map-get? investment-portfolios tx-sender)
            ))
            (voting-power (get total-equity-tokens portfolio))
        )
        ;; Validation
        (asserts! (get kyc-verified investor-data) ERR_KYC_NOT_COMPLETED)
        (asserts! (< stacks-block-height (get voting-deadline proposal)) ERR_VOTING_ENDED)
        (asserts! (> voting-power u0) ERR_INSUFFICIENT_TOKENS)
        (asserts! (is-none (map-get? governance-votes {proposal-id: proposal-id, voter: tx-sender})) ERR_INVALID_VOTE)
        
        ;; Record vote
        (map-set governance-votes 
            {proposal-id: proposal-id, voter: tx-sender}
            {
                vote-for: vote-for,
                voting-power: voting-power,
                voted-at: stacks-block-height
            }
        )
        
        ;; Update proposal vote counts
        (map-set governance-proposals proposal-id 
            (merge proposal 
                {
                    votes-for: (if vote-for (+ (get votes-for proposal) voting-power) (get votes-for proposal)),
                    votes-against: (if vote-for (get votes-against proposal) (+ (get votes-against proposal) voting-power)),
                    total-votes: (+ (get total-votes proposal) voting-power)
                }
            )
        )
        
        (ok true)
    )
)

;; Record investment in portfolio
(define-public (record-investment (investor principal) (campaign-id uint) (tokens uint) (amount uint))
    (begin
        ;; Only authorized contracts can record investments
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
        
        ;; Update investor portfolio
        (update-investor-portfolio investor campaign-id tokens amount)
        
        ;; Update investor stats
        (let 
            (
                (investor-data (unwrap! (map-get? investors investor) ERR_NOT_FOUND))
            )
            (map-set investors investor 
                (merge investor-data 
                    {
                        total-invested: (+ (get total-invested investor-data) amount),
                        active-investments: (+ (get active-investments investor-data) u1),
                        last-activity: stacks-block-height
                    }
                )
            )
        )
        
        (ok true)
    )
)

;; Read-only Functions

;; Get investor profile
(define-read-only (get-investor (investor principal))
    (map-get? investors investor)
)

;; Get investor portfolio
(define-read-only (get-investment-portfolio (investor principal))
    (default-to 
        {total-investments: u0, total-equity-tokens: u0, active-campaigns: u0, 
         portfolio-value: u0, last-updated: u0, diversification-score: u0}
        (map-get? investment-portfolios investor)
    )
)

;; Get KYC verification status
(define-read-only (get-kyc-verification (investor principal))
    (map-get? kyc-verifications investor)
)

;; Get pending dividends
(define-read-only (get-pending-dividends (investor principal) (campaign-id uint))
    (match (map-get? dividend-records {campaign-id: campaign-id, investor: investor})
        record (get pending-amount record)
        u0
    )
)

;; Calculate dividend share
(define-read-only (calculate-dividend-share-public (campaign-id uint) (investor principal) (total-pool uint))
    (calculate-dividend-share campaign-id investor total-pool)
)

;; Get governance proposal
(define-read-only (get-governance-proposal (proposal-id uint))
    (map-get? governance-proposals proposal-id)
)

;; Get governance vote
(define-read-only (get-governance-vote (proposal-id uint) (voter principal))
    (map-get? governance-votes {proposal-id: proposal-id, voter: voter})
)

;; Get voting power for campaign
(define-read-only (get-voting-power (investor principal) (campaign-id uint))
    (match (map-get? investment-portfolios investor)
        portfolio (get total-equity-tokens portfolio)
        u0
    )
)

;; Get investor message
(define-read-only (get-investor-message (investor principal) (message-id uint))
    (map-get? investor-messages {investor: investor, message-id: message-id})
)

;; Get platform investor statistics
(define-read-only (get-platform-investor-stats)
    {
        total-investors: (var-get total-investors),
        total-kyc-verified: (var-get total-kyc-verified),
        total-dividends-distributed: (var-get total-dividends-distributed),
        proposal-counter: (var-get proposal-counter)
    }
)

;; title: investor-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

