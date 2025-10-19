;; title: offset-auction
;; version: 1.0.0
;; summary: A smart contract facilitating Dutch and English auctions for carbon credit batch sales
;; description: This contract enables the creation and management of two types of auctions:
;;              - Dutch auctions: price decreases over time until a buyer accepts
;;              - English auctions: traditional ascending bid auction with highest bidder winning

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-auction-ended (err u103))
(define-constant err-auction-not-ended (err u104))
(define-constant err-invalid-price (err u105))
(define-constant err-invalid-bid (err u106))
(define-constant err-not-seller (err u107))
(define-constant err-not-winner (err u108))
(define-constant err-already-finalized (err u109))
(define-constant err-invalid-parameters (err u110))
(define-constant err-auction-active (err u111))

;; Auction types
(define-constant DUTCH_AUCTION u1)
(define-constant ENGLISH_AUCTION u2)

;; data vars
(define-data-var auction-nonce uint u0)

;; data maps
;; Main auction storage
(define-map auctions
  uint
  {
    seller: principal,
    auction-type: uint,
    carbon-credits: uint,
    start-price: uint,
    reserve-price: uint,
    start-block: uint,
    end-block: uint,
    price-decrease-per-block: uint, ;; Only for Dutch auctions
    current-highest-bid: uint,       ;; Only for English auctions
    current-highest-bidder: (optional principal), ;; Only for English auctions
    finalized: bool,
    winner: (optional principal),
    final-price: uint
  }
)

;; Track bids for English auctions
(define-map bids
  { auction-id: uint, bidder: principal }
  { amount: uint, block-height: uint }
)

;; private functions

;; Calculate current Dutch auction price based on block height
(define-private (calculate-dutch-price (auction-id uint) (current-block uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) u0))
    (blocks-elapsed (- current-block (get start-block auction)))
    (price-decrease (* blocks-elapsed (get price-decrease-per-block auction)))
    (current-price (if (> price-decrease (get start-price auction))
                      (get reserve-price auction)
                      (- (get start-price auction) price-decrease)))
  )
    ;; Ensure price doesn't go below reserve price
    (if (< current-price (get reserve-price auction))
      (get reserve-price auction)
      current-price
    )
  )
)

;; public functions

;; Create a new Dutch auction
(define-public (create-dutch-auction
  (carbon-credits uint)
  (start-price uint)
  (reserve-price uint)
  (duration-blocks uint)
  (price-decrease-per-block uint))
  (let (
    (auction-id (var-get auction-nonce))
  )
    ;; Validate parameters
    (asserts! (> carbon-credits u0) err-invalid-parameters)
    (asserts! (> start-price reserve-price) err-invalid-parameters)
    (asserts! (> duration-blocks u0) err-invalid-parameters)
    (asserts! (> price-decrease-per-block u0) err-invalid-parameters)

    ;; Create auction
    (map-set auctions auction-id {
      seller: tx-sender,
      auction-type: DUTCH_AUCTION,
      carbon-credits: carbon-credits,
      start-price: start-price,
      reserve-price: reserve-price,
      start-block: stacks-block-height,
      end-block: (+ stacks-block-height duration-blocks),
      price-decrease-per-block: price-decrease-per-block,
      current-highest-bid: u0,
      current-highest-bidder: none,
      finalized: false,
      winner: none,
      final-price: u0
    })

    ;; Increment nonce
    (var-set auction-nonce (+ auction-id u1))
    (ok auction-id)
  )
)

;; Create a new English auction
(define-public (create-english-auction
  (carbon-credits uint)
  (starting-bid uint)
  (reserve-price uint)
  (duration-blocks uint))
  (let (
    (auction-id (var-get auction-nonce))
  )
    ;; Validate parameters
    (asserts! (> carbon-credits u0) err-invalid-parameters)
    (asserts! (> starting-bid u0) err-invalid-parameters)
    (asserts! (>= reserve-price starting-bid) err-invalid-parameters)
    (asserts! (> duration-blocks u0) err-invalid-parameters)

    ;; Create auction
    (map-set auctions auction-id {
      seller: tx-sender,
      auction-type: ENGLISH_AUCTION,
      carbon-credits: carbon-credits,
      start-price: starting-bid,
      reserve-price: reserve-price,
      start-block: stacks-block-height,
      end-block: (+ stacks-block-height duration-blocks),
      price-decrease-per-block: u0,
      current-highest-bid: u0,
      current-highest-bidder: none,
      finalized: false,
      winner: none,
      final-price: u0
    })

    ;; Increment nonce
    (var-set auction-nonce (+ auction-id u1))
    (ok auction-id)
  )
)

;; Buy at current Dutch auction price
(define-public (buy-dutch-auction (auction-id uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) err-not-found))
    (current-price (calculate-dutch-price auction-id stacks-block-height))
  )
    ;; Validate auction
    (asserts! (is-eq (get auction-type auction) DUTCH_AUCTION) err-invalid-parameters)
    (asserts! (< stacks-block-height (get end-block auction)) err-auction-ended)
    (asserts! (is-eq (get finalized auction) false) err-already-finalized)

    ;; Transfer payment from buyer to seller
    (try! (stx-transfer? current-price tx-sender (get seller auction)))

    ;; Update auction as finalized
    (map-set auctions auction-id (merge auction {
      finalized: true,
      winner: (some tx-sender),
      final-price: current-price
    }))

    (ok current-price)
  )
)

;; Place bid in English auction
(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) err-not-found))
    (previous-bidder (get current-highest-bidder auction))
    (previous-bid (get current-highest-bid auction))
  )
    ;; Validate auction
    (asserts! (is-eq (get auction-type auction) ENGLISH_AUCTION) err-invalid-parameters)
    (asserts! (< stacks-block-height (get end-block auction)) err-auction-ended)
    (asserts! (is-eq (get finalized auction) false) err-already-finalized)

    ;; Validate bid
    (asserts! (> bid-amount previous-bid) err-invalid-bid)
    (asserts! (>= bid-amount (get start-price auction)) err-invalid-bid)

    ;; Refund previous bidder if exists
    (match previous-bidder
      prev-bidder (try! (stx-transfer? previous-bid tx-sender prev-bidder))
      true
    )

    ;; Transfer new bid from bidder to contract
    (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))

    ;; Record bid
    (map-set bids { auction-id: auction-id, bidder: tx-sender }
      { amount: bid-amount, block-height: stacks-block-height }
    )

    ;; Update auction with new highest bid
    (map-set auctions auction-id (merge auction {
      current-highest-bid: bid-amount,
      current-highest-bidder: (some tx-sender)
    }))

    (ok true)
  )
)

;; Finalize English auction (can be called by anyone after auction ends)
(define-public (finalize-english-auction (auction-id uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) err-not-found))
    (highest-bidder (get current-highest-bidder auction))
    (highest-bid (get current-highest-bid auction))
  )
    ;; Validate auction
    (asserts! (is-eq (get auction-type auction) ENGLISH_AUCTION) err-invalid-parameters)
    (asserts! (>= stacks-block-height (get end-block auction)) err-auction-not-ended)
    (asserts! (is-eq (get finalized auction) false) err-already-finalized)

    ;; Check if reserve price was met
    (if (>= highest-bid (get reserve-price auction))
      (begin
        ;; Transfer payment to seller
        (try! (as-contract (stx-transfer? highest-bid tx-sender (get seller auction))))

        ;; Update auction as finalized with winner
        (map-set auctions auction-id (merge auction {
          finalized: true,
          winner: highest-bidder,
          final-price: highest-bid
        }))
        (ok true)
      )
      (begin
        ;; Reserve not met - refund highest bidder if exists
        (match highest-bidder
          bidder (try! (as-contract (stx-transfer? highest-bid tx-sender bidder)))
          true
        )

        ;; Update auction as finalized with no winner
        (map-set auctions auction-id (merge auction {
          finalized: true,
          winner: none,
          final-price: u0
        }))
        (ok false)
      )
    )
  )
)

;; Cancel auction (only seller, only before any bids/sales)
(define-public (cancel-auction (auction-id uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) err-not-found))
  )
    ;; Only seller can cancel
    (asserts! (is-eq tx-sender (get seller auction)) err-not-seller)

    ;; Can't cancel if already finalized
    (asserts! (is-eq (get finalized auction) false) err-already-finalized)

    ;; For English auctions, can't cancel if there are bids
    (if (is-eq (get auction-type auction) ENGLISH_AUCTION)
      (asserts! (is-eq (get current-highest-bid auction) u0) err-auction-active)
      true
    )

    ;; Mark as finalized with no winner
    (map-set auctions auction-id (merge auction {
      finalized: true,
      winner: none,
      final-price: u0
    }))

    (ok true)
  )
)

;; read only functions

;; Get auction details
(define-read-only (get-auction (auction-id uint))
  (map-get? auctions auction-id)
)

;; Get current Dutch auction price
(define-read-only (get-dutch-price (auction-id uint))
  (let (
    (auction (unwrap! (map-get? auctions auction-id) err-not-found))
  )
    (asserts! (is-eq (get auction-type auction) DUTCH_AUCTION) err-invalid-parameters)
    (ok (calculate-dutch-price auction-id stacks-block-height))
  )
)

;; Get bid details
(define-read-only (get-bid (auction-id uint) (bidder principal))
  (map-get? bids { auction-id: auction-id, bidder: bidder })
)

;; Get current auction nonce (next auction ID)
(define-read-only (get-auction-nonce)
  (ok (var-get auction-nonce))
)

;; Check if auction is active
(define-read-only (is-auction-active (auction-id uint))
  (match (map-get? auctions auction-id)
    auction (ok (and
      (< stacks-block-height (get end-block auction))
      (is-eq (get finalized auction) false)
    ))
    err-not-found
  )
)
