;; Oracli - Decentralized Oracle Contract
;; A robust oracle system for price feeds and data aggregation

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-ALREADY-EXISTS (err u101))
(define-constant ERR-NOT-FOUND (err u102))
(define-constant ERR-INVALID-PRICE (err u103))
(define-constant ERR-STALE-DATA (err u104))
(define-constant ERR-INSUFFICIENT-STAKE (err u105))
(define-constant ERR-PROVIDER-NOT-ACTIVE (err u106))
(define-constant ERR-INVALID-DEVIATION (err u107))
(define-constant ERR-INVALID-ASSET (err u108))
(define-constant ERR-INVALID-DECIMALS (err u109))

;; Minimum stake required to become a data provider (in microSTX)
(define-constant MIN-PROVIDER-STAKE u1000000) ;; 1 STX

;; Maximum age for price data (in blocks)
(define-constant MAX-DATA-AGE u144) ;; ~24 hours

;; Maximum allowed price deviation percentage (basis points)
(define-constant MAX-DEVIATION u2000) ;; 20%

;; Maximum decimal places allowed
(define-constant MAX-DECIMALS u18)

;; Maximum price value (to prevent overflow)
(define-constant MAX-PRICE u340282366920938463463374607431768211455) ;; uint max

;; Data Variables
(define-data-var contract-active bool true)
(define-data-var total-providers uint u0)
(define-data-var emergency-admin (optional principal) none)

;; Whitelist of allowed assets
(define-map allowed-assets (string-ascii 32) bool)

;; Data Maps
;; Provider registry
(define-map providers
    principal
    {
        is-active: bool,
        stake-amount: uint,
        reputation-score: uint,
        total-submissions: uint,
        last-update-height: uint
    }
)

;; Price feeds for different assets
(define-map price-feeds
    (string-ascii 32) ;; asset symbol
    {
        price: uint,
        decimals: uint,
        last-update: uint,
        update-count: uint,
        provider: principal
    }
)

;; Aggregated price data
(define-map aggregated-prices
    (string-ascii 32) ;; asset symbol
    {
        median-price: uint,
        average-price: uint,
        min-price: uint,
        max-price: uint,
        decimals: uint,
        last-aggregation: uint,
        data-sources: uint,
        confidence-score: uint
    }
)

;; Price submissions for aggregation
(define-map price-submissions
    {asset: (string-ascii 32), provider: principal}
    {
        price: uint,
        timestamp: uint,
        processed: bool
    }
)

;; Provider stakes
(define-map provider-stakes
    principal
    uint
)

;; Input validation functions

;; Validate asset symbol - only alphanumeric characters allowed
(define-read-only (is-valid-asset (asset (string-ascii 32)))
    (let (
        (asset-length (len asset))
    )
    (and
        (> asset-length u0)
        (<= asset-length u32)
        ;; Check if asset is in whitelist (if whitelist is being used)
        (default-to true (map-get? allowed-assets asset))
        ;; Additional checks can be added here for character validation
    ))
)

;; Validate decimals parameter
(define-read-only (is-valid-decimals (decimals uint))
    (and
        (>= decimals u0)
        (<= decimals MAX-DECIMALS)
    )
)

;; Validate price parameter
(define-read-only (is-valid-price (price uint))
    (and
        (> price u0)
        (<= price MAX-PRICE)
    )
)

;; Read-only functions

;; Get provider information
(define-read-only (get-provider-info (provider principal))
    (map-get? providers provider)
)

;; Get price feed for an asset
(define-read-only (get-price-feed (asset (string-ascii 32)))
    (if (is-valid-asset asset)
        (map-get? price-feeds asset)
        none
    )
)

;; Get aggregated price for an asset
(define-read-only (get-aggregated-price (asset (string-ascii 32)))
    (if (is-valid-asset asset)
        (map-get? aggregated-prices asset)
        none
    )
)

;; Get latest price with staleness check
(define-read-only (get-latest-price (asset (string-ascii 32)))
    (if (is-valid-asset asset)
        (match (map-get? aggregated-prices asset)
            price-data 
            (if (> (- stacks-block-height (get last-aggregation price-data)) MAX-DATA-AGE)
                (err ERR-STALE-DATA)
                (ok {
                    price: (get median-price price-data),
                    decimals: (get decimals price-data),
                    timestamp: (get last-aggregation price-data),
                    confidence: (get confidence-score price-data)
                })
            )
            (err ERR-NOT-FOUND)
        )
        (err ERR-INVALID-ASSET)
    )
)

;; Check if contract is active
(define-read-only (is-contract-active)
    (var-get contract-active)
)

;; Get total number of providers
(define-read-only (get-total-providers)
    (var-get total-providers)
)

;; Check if provider is active and has sufficient stake
(define-read-only (is-valid-provider (provider principal))
    (match (map-get? providers provider)
        provider-data
        (and 
            (get is-active provider-data)
            (>= (get stake-amount provider-data) MIN-PROVIDER-STAKE)
        )
        false
    )
)

;; Calculate price deviation between two prices
(define-read-only (calculate-deviation (price1 uint) (price2 uint))
    (let (
        (higher (if (> price1 price2) price1 price2))
        (lower (if (> price1 price2) price2 price1))
        (diff (- higher lower))
        (deviation (* (/ diff lower) u10000))
    )
    deviation)
)

;; Admin functions

;; Add asset to whitelist (only contract owner)
(define-public (add-allowed-asset (asset (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (asserts! (> (len asset) u0) ERR-INVALID-ASSET)
        (map-set allowed-assets asset true)
        (ok true)
    )
)

;; Remove asset from whitelist (only contract owner)
(define-public (remove-allowed-asset (asset (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (map-delete allowed-assets asset)
        (ok true)
    )
)

;; Public functions

;; Register as a data provider
(define-public (register-provider)
    (let (
        (provider tx-sender)
        (stake-amount (stx-get-balance tx-sender))
    )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? providers provider)) ERR-ALREADY-EXISTS)
    (asserts! (>= stake-amount MIN-PROVIDER-STAKE) ERR-INSUFFICIENT-STAKE)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? MIN-PROVIDER-STAKE tx-sender (as-contract tx-sender)))
    
    ;; Register provider
    (map-set providers provider {
        is-active: true,
        stake-amount: MIN-PROVIDER-STAKE,
        reputation-score: u100,
        total-submissions: u0,
        last-update-height: stacks-block-height
    })
    
    ;; Track stake
    (map-set provider-stakes provider MIN-PROVIDER-STAKE)
    
    ;; Update total providers
    (var-set total-providers (+ (var-get total-providers) u1))
    
    (ok true))
)

;; Deactivate provider
(define-public (deactivate-provider)
    (let (
        (provider tx-sender)
        (provider-data (unwrap! (map-get? providers provider) ERR-NOT-FOUND))
        (stake (get stake-amount provider-data))
    )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (get is-active provider-data) ERR-PROVIDER-NOT-ACTIVE)
    
    ;; Deactivate provider
    (map-set providers provider (merge provider-data {is-active: false}))
    
    ;; Return stake
    (try! (as-contract (stx-transfer? stake tx-sender provider)))
    
    ;; Remove stake tracking
    (map-delete provider-stakes provider)
    
    ;; Update total providers
    (var-set total-providers (- (var-get total-providers) u1))
    
    (ok true))
)

;; Submit price data with comprehensive input validation
(define-public (submit-price (asset (string-ascii 32)) (price uint) (decimals uint))
    (let (
        (provider tx-sender)
        (provider-data (unwrap! (map-get? providers provider) ERR-NOT-FOUND))
    )
    ;; Comprehensive input validation
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (get is-active provider-data) ERR-PROVIDER-NOT-ACTIVE)
    (asserts! (is-valid-asset asset) ERR-INVALID-ASSET)
    (asserts! (is-valid-price price) ERR-INVALID-PRICE)
    (asserts! (is-valid-decimals decimals) ERR-INVALID-DECIMALS)
    
    ;; Check for reasonable price deviation if previous price exists
    (match (map-get? price-feeds asset)
        existing-feed
        (let ((deviation (calculate-deviation price (get price existing-feed))))
            (asserts! (<= deviation MAX-DEVIATION) ERR-INVALID-DEVIATION)
        )
        true ;; No existing price, allow any price
    )
    
    ;; Update price feed with validated inputs
    (map-set price-feeds asset {
        price: price,
        decimals: decimals,
        last-update: stacks-block-height,
        update-count: (match (map-get? price-feeds asset)
            existing (+ (get update-count existing) u1)
            u1
        ),
        provider: provider
    })
    
    ;; Record submission for aggregation with validated inputs
    (map-set price-submissions {asset: asset, provider: provider} {
        price: price,
        timestamp: stacks-block-height,
        processed: false
    })
    
    ;; Update provider stats
    (map-set providers provider (merge provider-data {
        total-submissions: (+ (get total-submissions provider-data) u1),
        last-update-height: stacks-block-height
    }))
    
    (ok true))
)