;; title: offset-router
;; version: 1.0.0
;; summary: Carbon credit trading router that automatically routes trades to the best available prices
;; description: This contract manages carbon credit trades across multiple exchanges,
;;              automatically routing orders to the exchange with the best price.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-EXCHANGE-NOT-FOUND (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-INVALID-PRICE (err u104))
(define-constant ERR-EXCHANGE-ALREADY-EXISTS (err u105))
(define-constant ERR-NO-EXCHANGES-AVAILABLE (err u106))
(define-constant ERR-TRADE-FAILED (err u107))
(define-constant ERR-INVALID-FEE (err u108))

;; Fee is in basis points (100 = 1%)
(define-constant DEFAULT-FEE-BPS u30) ;; 0.3%
(define-constant MAX-FEE-BPS u1000) ;; 10% max

;; data vars
;;
(define-data-var fee-bps uint DEFAULT-FEE-BPS)
(define-data-var total-volume uint u0)
(define-data-var total-fees-collected uint u0)

;; data maps
;;

;; Exchange registry - stores exchange information
;; price-per-ton is in micro-STX (1 STX = 1,000,000 micro-STX)
(define-map exchanges
    { exchange-id: uint }
    {
        name: (string-ascii 50),
        price-per-ton: uint,
        available-tons: uint,
        is-active: bool,
        total-traded: uint
    }
)

;; Track next exchange ID
(define-data-var next-exchange-id uint u1)

;; User balances for carbon credits (in tons)
(define-map user-credits
    { user: principal }
    { balance: uint }
)

;; Trade history
(define-map trade-history
    { trade-id: uint }
    {
        buyer: principal,
        exchange-id: uint,
        amount-tons: uint,
        price-paid: uint,
        fee-paid: uint,
        block-height: uint
    }
)

(define-data-var next-trade-id uint u1)

;; public functions
;;

;; Register a new exchange
(define-public (register-exchange (name (string-ascii 50)) (price-per-ton uint) (available-tons uint))
    (let
        (
            (exchange-id (var-get next-exchange-id))
        )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> price-per-ton u0) ERR-INVALID-PRICE)

        (map-set exchanges
            { exchange-id: exchange-id }
            {
                name: name,
                price-per-ton: price-per-ton,
                available-tons: available-tons,
                is-active: true,
                total-traded: u0
            }
        )

        (var-set next-exchange-id (+ exchange-id u1))
        (ok exchange-id)
    )
)

;; Update exchange pricing and availability
(define-public (update-exchange (exchange-id uint) (price-per-ton uint) (available-tons uint) (is-active bool))
    (let
        (
            (exchange (unwrap! (map-get? exchanges { exchange-id: exchange-id }) ERR-EXCHANGE-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> price-per-ton u0) ERR-INVALID-PRICE)

        (map-set exchanges
            { exchange-id: exchange-id }
            (merge exchange {
                price-per-ton: price-per-ton,
                available-tons: available-tons,
                is-active: is-active
            })
        )

        (ok true)
    )
)

;; Buy carbon credits - automatically routes to best price
(define-public (buy-credits (amount-tons uint))
    (let
        (
            (best-exchange (unwrap! (get-best-exchange amount-tons) ERR-NO-EXCHANGES-AVAILABLE))
            (exchange-id (get exchange-id best-exchange))
            (price-per-ton (get price-per-ton best-exchange))
            (total-price (* amount-tons price-per-ton))
            (fee (/ (* total-price (var-get fee-bps)) u10000))
            (total-cost (+ total-price fee))
            (trade-id (var-get next-trade-id))
            (exchange-data (unwrap! (map-get? exchanges { exchange-id: exchange-id }) ERR-EXCHANGE-NOT-FOUND))
        )
        (asserts! (> amount-tons u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (get available-tons exchange-data) amount-tons) ERR-INSUFFICIENT-BALANCE)

        ;; Transfer STX from buyer to contract
        (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))

        ;; Update exchange available tons
        (map-set exchanges
            { exchange-id: exchange-id }
            (merge exchange-data {
                available-tons: (- (get available-tons exchange-data) amount-tons),
                total-traded: (+ (get total-traded exchange-data) amount-tons)
            })
        )

        ;; Update user credits
        (match (map-get? user-credits { user: tx-sender })
            user-data (map-set user-credits
                { user: tx-sender }
                { balance: (+ (get balance user-data) amount-tons) }
            )
            (map-set user-credits
                { user: tx-sender }
                { balance: amount-tons }
            )
        )

        ;; Record trade
        (map-set trade-history
            { trade-id: trade-id }
            {
                buyer: tx-sender,
                exchange-id: exchange-id,
                amount-tons: amount-tons,
                price-paid: total-price,
                fee-paid: fee,
                block-height: stacks-block-height
            }
        )

        ;; Update stats
        (var-set next-trade-id (+ trade-id u1))
        (var-set total-volume (+ (var-get total-volume) amount-tons))
        (var-set total-fees-collected (+ (var-get total-fees-collected) fee))

        (ok {
            trade-id: trade-id,
            exchange-id: exchange-id,
            amount-tons: amount-tons,
            total-cost: total-cost,
            fee: fee
        })
    )
)

;; Buy from a specific exchange (override routing)
(define-public (buy-credits-from-exchange (exchange-id uint) (amount-tons uint))
    (let
        (
            (exchange (unwrap! (map-get? exchanges { exchange-id: exchange-id }) ERR-EXCHANGE-NOT-FOUND))
            (price-per-ton (get price-per-ton exchange))
            (total-price (* amount-tons price-per-ton))
            (fee (/ (* total-price (var-get fee-bps)) u10000))
            (total-cost (+ total-price fee))
            (trade-id (var-get next-trade-id))
        )
        (asserts! (> amount-tons u0) ERR-INVALID-AMOUNT)
        (asserts! (get is-active exchange) ERR-EXCHANGE-NOT-FOUND)
        (asserts! (>= (get available-tons exchange) amount-tons) ERR-INSUFFICIENT-BALANCE)

        ;; Transfer STX from buyer to contract
        (try! (stx-transfer? total-cost tx-sender (as-contract tx-sender)))

        ;; Update exchange
        (map-set exchanges
            { exchange-id: exchange-id }
            (merge exchange {
                available-tons: (- (get available-tons exchange) amount-tons),
                total-traded: (+ (get total-traded exchange) amount-tons)
            })
        )

        ;; Update user credits
        (match (map-get? user-credits { user: tx-sender })
            user-data (map-set user-credits
                { user: tx-sender }
                { balance: (+ (get balance user-data) amount-tons) }
            )
            (map-set user-credits
                { user: tx-sender }
                { balance: amount-tons }
            )
        )

        ;; Record trade
        (map-set trade-history
            { trade-id: trade-id }
            {
                buyer: tx-sender,
                exchange-id: exchange-id,
                amount-tons: amount-tons,
                price-paid: total-price,
                fee-paid: fee,
                block-height: stacks-block-height
            }
        )

        ;; Update stats
        (var-set next-trade-id (+ trade-id u1))
        (var-set total-volume (+ (var-get total-volume) amount-tons))
        (var-set total-fees-collected (+ (var-get total-fees-collected) fee))

        (ok {
            trade-id: trade-id,
            exchange-id: exchange-id,
            amount-tons: amount-tons,
            total-cost: total-cost,
            fee: fee
        })
    )
)

;; Update fee (only contract owner)
(define-public (set-fee (new-fee-bps uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-fee-bps MAX-FEE-BPS) ERR-INVALID-FEE)
        (var-set fee-bps new-fee-bps)
        (ok true)
    )
)

;; Withdraw collected fees (only contract owner)
(define-public (withdraw-fees (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER)))
        (ok true)
    )
)

;; read only functions
;;

;; Get exchange information
(define-read-only (get-exchange (exchange-id uint))
    (map-get? exchanges { exchange-id: exchange-id })
)

;; Get user credit balance
(define-read-only (get-user-balance (user principal))
    (default-to { balance: u0 }
        (map-get? user-credits { user: user })
    )
)

;; Get trade information
(define-read-only (get-trade (trade-id uint))
    (map-get? trade-history { trade-id: trade-id })
)

;; Get current fee
(define-read-only (get-fee-bps)
    (ok (var-get fee-bps))
)

;; Get total volume
(define-read-only (get-total-volume)
    (ok (var-get total-volume))
)

;; Get total fees collected
(define-read-only (get-total-fees-collected)
    (ok (var-get total-fees-collected))
)

;; Calculate quote for buying credits (including fees)
(define-read-only (get-quote (amount-tons uint))
    (match (get-best-exchange amount-tons)
        best-exchange
            (let
                (
                    (price-per-ton (get price-per-ton best-exchange))
                    (total-price (* amount-tons price-per-ton))
                    (fee (/ (* total-price (var-get fee-bps)) u10000))
                )
                (ok {
                    exchange-id: (get exchange-id best-exchange),
                    exchange-name: (get name best-exchange),
                    price-per-ton: price-per-ton,
                    subtotal: total-price,
                    fee: fee,
                    total: (+ total-price fee)
                })
            )
        ERR-NO-EXCHANGES-AVAILABLE
    )
)

;; Get quote for specific exchange
(define-read-only (get-quote-from-exchange (exchange-id uint) (amount-tons uint))
    (match (map-get? exchanges { exchange-id: exchange-id })
        exchange
            (let
                (
                    (price-per-ton (get price-per-ton exchange))
                    (total-price (* amount-tons price-per-ton))
                    (fee (/ (* total-price (var-get fee-bps)) u10000))
                )
                (if (and (get is-active exchange) (>= (get available-tons exchange) amount-tons))
                    (ok {
                        exchange-id: exchange-id,
                        exchange-name: (get name exchange),
                        price-per-ton: price-per-ton,
                        subtotal: total-price,
                        fee: fee,
                        total: (+ total-price fee)
                    })
                    ERR-INSUFFICIENT-BALANCE
                )
            )
        ERR-EXCHANGE-NOT-FOUND
    )
)

;; private functions
;;

;; Find the best exchange for a given amount
;; Returns exchange with lowest price that has sufficient availability
(define-private (get-best-exchange (amount-tons uint))
    (let
        (
            (exchange-1 (map-get? exchanges { exchange-id: u1 }))
            (exchange-2 (map-get? exchanges { exchange-id: u2 }))
            (exchange-3 (map-get? exchanges { exchange-id: u3 }))
            (exchange-4 (map-get? exchanges { exchange-id: u4 }))
            (exchange-5 (map-get? exchanges { exchange-id: u5 }))
        )
        ;; Start with none and compare each exchange
        (let
            (
                (best (fold compare-exchanges
                    (list exchange-1 exchange-2 exchange-3 exchange-4 exchange-5)
                    { best: none, min-price: u999999999999, amount: amount-tons }
                ))
            )
            (get best best)
        )
    )
)

;; Helper function to compare exchanges and find the best price
(define-private (compare-exchanges
    (exchange (optional {name: (string-ascii 50), price-per-ton: uint, available-tons: uint, is-active: bool, total-traded: uint}))
    (state {best: (optional {exchange-id: uint, name: (string-ascii 50), price-per-ton: uint}), min-price: uint, amount: uint}))
    (match exchange
        ex
            (if (and
                    (get is-active ex)
                    (>= (get available-tons ex) (get amount state))
                    (< (get price-per-ton ex) (get min-price state)))
                ;; Found a better exchange
                {
                    best: (some {
                        exchange-id: (get-exchange-id-from-data ex),
                        name: (get name ex),
                        price-per-ton: (get price-per-ton ex)
                    }),
                    min-price: (get price-per-ton ex),
                    amount: (get amount state)
                }
                ;; Keep current best
                state
            )
        ;; No exchange data, keep current best
        state
    )
)

;; Helper to derive exchange ID from comparison
;; This is a workaround since we can't pass exchange-id in the fold
(define-private (get-exchange-id-from-data
    (exchange {name: (string-ascii 50), price-per-ton: uint, available-tons: uint, is-active: bool, total-traded: uint}))
    ;; Try to match against known exchanges - simplified version
    ;; In production, you might want a better ID tracking mechanism
    (let
        (
            (ex-1 (map-get? exchanges { exchange-id: u1 }))
            (ex-2 (map-get? exchanges { exchange-id: u2 }))
            (ex-3 (map-get? exchanges { exchange-id: u3 }))
            (ex-4 (map-get? exchanges { exchange-id: u4 }))
            (ex-5 (map-get? exchanges { exchange-id: u5 }))
        )
        (if (is-eq (some exchange) ex-1) u1
        (if (is-eq (some exchange) ex-2) u2
        (if (is-eq (some exchange) ex-3) u3
        (if (is-eq (some exchange) ex-4) u4
        (if (is-eq (some exchange) ex-5) u5
        u1)))))
    )
)
