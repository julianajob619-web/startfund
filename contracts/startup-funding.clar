;; StartFund - Startup Funding Contract
;; Tokenized crowdfunding for startups with transparent equity raises

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_CAMPAIGN (err u102))
(define-constant ERR_CAMPAIGN_ENDED (err u103))
(define-constant ERR_CAMPAIGN_NOT_ACTIVE (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_BELOW_MINIMUM (err u106))
(define-constant ERR_ABOVE_MAXIMUM (err u107))
(define-constant ERR_GOAL_NOT_REACHED (err u108))
(define-constant ERR_ALREADY_FINALIZED (err u109))
(define-constant ERR_FUNDS_ALREADY_WITHDRAWN (err u110))

;; Platform Parameters
(define-constant PLATFORM_FEE_PERCENT u200)      ;; 2% platform fee
(define-constant MIN_FUNDING_GOAL u1000000000)   ;; 1,000 STX minimum goal
(define-constant MAX_FUNDING_GOAL u1000000000000) ;; 1,000,000 STX maximum goal
(define-constant MIN_CAMPAIGN_DURATION u4320)    ;; 30 days minimum (6 blocks/hour * 24 * 30)
(define-constant MAX_CAMPAIGN_DURATION u17280)   ;; 120 days maximum
(define-constant MIN_EQUITY_PERCENT u100)        ;; 1% minimum equity
(define-constant MAX_EQUITY_PERCENT u5000)       ;; 50% maximum equity
(define-constant TOKENS_PER_PERCENT u100)        ;; 100 tokens per 1% equity

;; Data Variables
(define-data-var campaign-counter uint u0)
(define-data-var total-campaigns uint u0)
(define-data-var total-funds-raised uint u0)
(define-data-var platform-treasury uint u0)
(define-data-var contract-admin principal CONTRACT_OWNER)

;; Data Maps
;; Campaign storage
(define-map campaigns
    uint
    {
        id: uint,
        startup: principal,
        name: (string-utf8 100),
        description: (string-utf8 500),
        funding-goal: uint,
        raised-amount: uint,
        equity-percent: uint,
        min-investment: uint,
        max-investment: uint,
        campaign-start: uint,
        campaign-end: uint,
        status: (string-ascii 20),
        total-investors: uint,
        tokens-issued: uint,
        funds-withdrawn: uint,
        platform-fee-paid: uint
    }
)

;; Individual investments
(define-map investments
    {campaign-id: uint, investor: principal}
    {
        investor: principal,
        amount-invested: uint,
        tokens-received: uint,
        investment-date: uint,
        refunded: bool
    }
)

;; Campaign investor lists
(define-map campaign-investors
    uint
    (list 1000 principal)
)

;; Startup information
(define-map startups
    principal
    {
        name: (string-utf8 100),
        description: (string-utf8 500),
        founded-date: uint,
        total-campaigns: uint,
        total-raised: uint,
        successful-campaigns: uint,
        verified: bool
    }
)

;; Campaign milestones
(define-map milestones
    {campaign-id: uint, milestone-id: uint}
    {
        description: (string-utf8 300),
        target-date: uint,
        completed: bool,
        completion-date: (optional uint),
        evidence: (string-utf8 200)
    }
)

;; Startup campaigns list
(define-map startup-campaigns
    principal
    (list 100 uint)
)

;; Investor campaign participation
(define-map investor-campaigns
    principal
    (list 500 uint)
)

;; Private Functions

;; Calculate platform fee
(define-private (calculate-platform-fee (amount uint))
    (/ (* amount PLATFORM_FEE_PERCENT) u10000)
)

;; Calculate equity tokens based on investment and campaign terms
(define-private (calculate-equity-tokens (campaign-id uint) (investment-amount uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) u0))
            (funding-goal (get funding-goal campaign))
            (equity-percent (get equity-percent campaign))
            (total-tokens (* equity-percent TOKENS_PER_PERCENT))
        )
        (/ (* investment-amount total-tokens) funding-goal)
    )
)

;; Update startup statistics
(define-private (update-startup-stats (startup principal) (amount-raised uint) (campaign-successful bool))
    (let 
        (
            (current-stats (default-to 
                {name: u"", description: u"", founded-date: stacks-block-height, total-campaigns: u0, 
                 total-raised: u0, successful-campaigns: u0, verified: false}
                (map-get? startups startup)
            ))
        )
        (map-set startups startup 
            (merge current-stats 
                {
                    total-campaigns: (+ (get total-campaigns current-stats) u1),
                    total-raised: (+ (get total-raised current-stats) amount-raised),
                    successful-campaigns: (if campaign-successful 
                        (+ (get successful-campaigns current-stats) u1) 
                        (get successful-campaigns current-stats)
                    )
                }
            )
        )
    )
)

;; Add campaign to startup's list
(define-private (add-campaign-to-startup (startup principal) (campaign-id uint))
    (let 
        (
            (current-campaigns (default-to (list) (map-get? startup-campaigns startup)))
        )
        (map-set startup-campaigns startup 
            (unwrap! (as-max-len? (append current-campaigns campaign-id) u100) false)
        )
    )
)

;; Add campaign to investor's participation list
(define-private (add-campaign-to-investor (investor principal) (campaign-id uint))
    (let 
        (
            (current-campaigns (default-to (list) (map-get? investor-campaigns investor)))
        )
        (map-set investor-campaigns investor 
            (unwrap! (as-max-len? (append current-campaigns campaign-id) u500) false)
        )
    )
)

;; Public Functions

;; Create a new funding campaign
(define-public (create-campaign 
    (name (string-utf8 100)) 
    (description (string-utf8 500))
    (funding-goal uint)
    (equity-percent uint)
    (min-investment uint)
    (max-investment uint)
    (duration-hours uint)
)
    (let 
        (
            (campaign-id (+ (var-get campaign-counter) u1))
            (campaign-start stacks-block-height)
            (campaign-end (+ campaign-start (* duration-hours u6))) ;; Approx 6 blocks per hour
        )
        ;; Validation
        (asserts! (> (len name) u0) ERR_INVALID_CAMPAIGN)
        (asserts! (> (len description) u0) ERR_INVALID_CAMPAIGN)
        (asserts! (and (>= funding-goal MIN_FUNDING_GOAL) (<= funding-goal MAX_FUNDING_GOAL)) ERR_INVALID_CAMPAIGN)
        (asserts! (and (>= equity-percent MIN_EQUITY_PERCENT) (<= equity-percent MAX_EQUITY_PERCENT)) ERR_INVALID_CAMPAIGN)
        (asserts! (> min-investment u0) ERR_INVALID_CAMPAIGN)
        (asserts! (>= max-investment min-investment) ERR_INVALID_CAMPAIGN)
        (asserts! (and (>= (* duration-hours u6) MIN_CAMPAIGN_DURATION) 
                      (<= (* duration-hours u6) MAX_CAMPAIGN_DURATION)) ERR_INVALID_CAMPAIGN)
        
        ;; Create campaign
        (map-set campaigns campaign-id 
            {
                id: campaign-id,
                startup: tx-sender,
                name: name,
                description: description,
                funding-goal: funding-goal,
                raised-amount: u0,
                equity-percent: equity-percent,
                min-investment: min-investment,
                max-investment: max-investment,
                campaign-start: campaign-start,
                campaign-end: campaign-end,
                status: "active",
                total-investors: u0,
                tokens-issued: u0,
                funds-withdrawn: u0,
                platform-fee-paid: u0
            }
        )
        
        ;; Initialize empty investor list
        (map-set campaign-investors campaign-id (list))
        
        ;; Update counters and startup info
        (var-set campaign-counter campaign-id)
        (var-set total-campaigns (+ (var-get total-campaigns) u1))
        (add-campaign-to-startup tx-sender campaign-id)
        
        (ok campaign-id)
    )
)

;; Invest in a campaign
(define-public (invest-in-campaign (campaign-id uint) (investment-amount uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR_NOT_FOUND))
            (tokens-to-receive (calculate-equity-tokens campaign-id investment-amount))
            (current-investors (default-to (list) (map-get? campaign-investors campaign-id)))
        )
        ;; Validation
        (asserts! (is-eq (get status campaign) "active") ERR_CAMPAIGN_NOT_ACTIVE)
        (asserts! (< stacks-block-height (get campaign-end campaign)) ERR_CAMPAIGN_ENDED)
        (asserts! (>= investment-amount (get min-investment campaign)) ERR_BELOW_MINIMUM)
        (asserts! (<= investment-amount (get max-investment campaign)) ERR_ABOVE_MAXIMUM)
        (asserts! (>= (stx-get-balance tx-sender) investment-amount) ERR_INSUFFICIENT_FUNDS)
        
        ;; Check if investment would exceed funding goal
        (asserts! (<= (+ (get raised-amount campaign) investment-amount) (get funding-goal campaign)) ERR_ABOVE_MAXIMUM)
        
        ;; Transfer investment to contract
        (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
        
        ;; Record investment
        (map-set investments 
            {campaign-id: campaign-id, investor: tx-sender}
            {
                investor: tx-sender,
                amount-invested: investment-amount,
                tokens-received: tokens-to-receive,
                investment-date: stacks-block-height,
                refunded: false
            }
        )
        
        ;; Add investor to campaign list if not already present
        (let 
            (
                (is-new-investor (is-none (index-of current-investors tx-sender)))
            )
            (if is-new-investor
                (map-set campaign-investors campaign-id 
                    (unwrap! (as-max-len? (append current-investors tx-sender) u1000) ERR_INVALID_CAMPAIGN)
                )
                true
            )
            
            ;; Update campaign
            (map-set campaigns campaign-id 
                (merge campaign 
                    {
                        raised-amount: (+ (get raised-amount campaign) investment-amount),
                        total-investors: (if is-new-investor 
                            (+ (get total-investors campaign) u1) 
                            (get total-investors campaign)
                        ),
                        tokens-issued: (+ (get tokens-issued campaign) tokens-to-receive)
                    }
                )
            )
        )
        
        ;; Update global stats and investor campaign list
        (var-set total-funds-raised (+ (var-get total-funds-raised) investment-amount))
        (add-campaign-to-investor tx-sender campaign-id)
        
        (ok tokens-to-receive)
    )
)

;; Finalize successful campaign
(define-public (finalize-campaign (campaign-id uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR_NOT_FOUND))
            (platform-fee (calculate-platform-fee (get raised-amount campaign)))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get startup campaign)) ERR_UNAUTHORIZED)
        (asserts! (>= stacks-block-height (get campaign-end campaign)) ERR_CAMPAIGN_NOT_ACTIVE)
        (asserts! (>= (get raised-amount campaign) (get funding-goal campaign)) ERR_GOAL_NOT_REACHED)
        (asserts! (is-eq (get status campaign) "active") ERR_ALREADY_FINALIZED)
        
        ;; Mark campaign as successful
        (map-set campaigns campaign-id 
            (merge campaign 
                {
                    status: "successful",
                    platform-fee-paid: platform-fee
                }
            )
        )
        
        ;; Transfer platform fee
        (try! (as-contract (stx-transfer? platform-fee tx-sender (var-get contract-admin))))
        (var-set platform-treasury (+ (var-get platform-treasury) platform-fee))
        
        ;; Update startup statistics
        (update-startup-stats (get startup campaign) (get raised-amount campaign) true)
        
        (ok true)
    )
)

;; Cancel campaign and refund investors
(define-public (cancel-campaign (campaign-id uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR_NOT_FOUND))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get startup campaign)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status campaign) "active") ERR_ALREADY_FINALIZED)
        
        ;; Mark campaign as cancelled
        (map-set campaigns campaign-id 
            (merge campaign {status: "cancelled"})
        )
        
        ;; Note: In a full implementation, this would automatically refund all investors
        ;; For simplicity, we're just marking as cancelled
        
        (ok true)
    )
)

;; Withdraw funds (startup only, after successful campaign)
(define-public (withdraw-funds (campaign-id uint) (amount uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR_NOT_FOUND))
            (available-funds (- (get raised-amount campaign) 
                               (+ (get funds-withdrawn campaign) (get platform-fee-paid campaign))))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get startup campaign)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status campaign) "successful") ERR_CAMPAIGN_NOT_ACTIVE)
        (asserts! (<= amount available-funds) ERR_INSUFFICIENT_FUNDS)
        
        ;; Transfer funds to startup
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
        
        ;; Update withdrawal amount
        (map-set campaigns campaign-id 
            (merge campaign 
                {funds-withdrawn: (+ (get funds-withdrawn campaign) amount)}
            )
        )
        
        (ok amount)
    )
)

;; Register startup information
(define-public (register-startup 
    (name (string-utf8 100)) 
    (description (string-utf8 500))
    (founded-date uint)
)
    (begin
        (asserts! (> (len name) u0) ERR_INVALID_CAMPAIGN)
        (asserts! (> (len description) u0) ERR_INVALID_CAMPAIGN)
        
        (map-set startups tx-sender 
            {
                name: name,
                description: description,
                founded-date: founded-date,
                total-campaigns: u0,
                total-raised: u0,
                successful-campaigns: u0,
                verified: false
            }
        )
        
        (ok true)
    )
)

;; Add milestone to campaign
(define-public (add-milestone 
    (campaign-id uint) 
    (milestone-id uint)
    (description (string-utf8 300))
    (target-date uint)
)
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR_NOT_FOUND))
        )
        ;; Validation
        (asserts! (is-eq tx-sender (get startup campaign)) ERR_UNAUTHORIZED)
        (asserts! (> (len description) u0) ERR_INVALID_CAMPAIGN)
        
        (map-set milestones 
            {campaign-id: campaign-id, milestone-id: milestone-id}
            {
                description: description,
                target-date: target-date,
                completed: false,
                completion-date: none,
                evidence: u""
            }
        )
        
        (ok true)
    )
)

;; Read-only Functions

;; Get campaign details
(define-read-only (get-campaign (campaign-id uint))
    (map-get? campaigns campaign-id)
)

;; Get investment details
(define-read-only (get-investment (campaign-id uint) (investor principal))
    (map-get? investments {campaign-id: campaign-id, investor: investor})
)

;; Get campaign statistics
(define-read-only (get-campaign-stats (campaign-id uint))
    (match (map-get? campaigns campaign-id)
        campaign 
            {
                raised-amount: (get raised-amount campaign),
                funding-goal: (get funding-goal campaign),
                total-investors: (get total-investors campaign),
                tokens-issued: (get tokens-issued campaign),
                completion-percentage: (/ (* (get raised-amount campaign) u100) (get funding-goal campaign))
            }
        {raised-amount: u0, funding-goal: u0, total-investors: u0, tokens-issued: u0, completion-percentage: u0}
    )
)

;; Calculate equity tokens for investment amount
(define-read-only (calculate-equity-tokens-public (campaign-id uint) (investment-amount uint))
    (calculate-equity-tokens campaign-id investment-amount)
)

;; Get startup information
(define-read-only (get-startup (startup principal))
    (default-to 
        {name: u"", description: u"", founded-date: u0, total-campaigns: u0, 
         total-raised: u0, successful-campaigns: u0, verified: false}
        (map-get? startups startup)
    )
)

;; Get campaigns created by startup
(define-read-only (get-startup-campaigns (startup principal))
    (default-to (list) (map-get? startup-campaigns startup))
)

;; Get campaigns invested in by investor
(define-read-only (get-investor-campaigns (investor principal))
    (default-to (list) (map-get? investor-campaigns investor))
)

;; Get campaign investors
(define-read-only (get-campaign-investors (campaign-id uint))
    (default-to (list) (map-get? campaign-investors campaign-id))
)

;; Get milestone details
(define-read-only (get-milestone (campaign-id uint) (milestone-id uint))
    (map-get? milestones {campaign-id: campaign-id, milestone-id: milestone-id})
)

;; Get platform statistics
(define-read-only (get-platform-stats)
    {
        total-campaigns: (var-get total-campaigns),
        total-funds-raised: (var-get total-funds-raised),
        platform-treasury: (var-get platform-treasury),
        campaign-counter: (var-get campaign-counter)
    }
)

;; Get current campaign count
(define-read-only (get-campaign-count)
    (var-get campaign-counter)
)

;; title: startup-funding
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

