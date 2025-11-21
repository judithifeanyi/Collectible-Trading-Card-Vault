;; Collectible Trading Card Vault Smart Contract
;; A secure vault system for managing and trading collectible cards

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PARAMS (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_NOT_FOR_SALE (err u105))
(define-constant ERR_INVALID_PRICE (err u106))
(define-constant ERR_TRADE_EXPIRED (err u107))
(define-constant ERR_TRADE_NOT_PENDING (err u108))
(define-constant ERR_TRANSFER_FAILED (err u109))

;; Data Variables
(define-data-var card-id-nonce uint u0)
(define-data-var trade-id-nonce uint u0)
(define-data-var platform-fee-percent uint u250) ;; 2.5% (basis points)

;; Data Maps
(define-map cards
  uint
  {
    owner: principal,
    name: (string-ascii 50),
    rarity: (string-ascii 20),
    edition: uint,
    created-at: uint,
    metadata-uri: (string-ascii 256)
  }
)

(define-map card-listings
  uint
  {
    seller: principal,
    price: uint,
    listed-at: uint
  }
)

(define-map trade-offers
  uint
  {
    initiator: principal,
    recipient: principal,
    offered-card: uint,
    requested-card: uint,
    status: (string-ascii 10),
    expires-at: uint,
    created-at: uint
  }
)

(define-map user-card-count principal uint)
(define-map user-collection (tuple (owner principal) (card-id uint)) bool)

;; Read-only functions
(define-read-only (get-card (card-id uint))
  (map-get? cards card-id)
)

(define-read-only (get-card-owner (card-id uint))
  (match (map-get? cards card-id)
    card (ok (get owner card))
    ERR_NOT_FOUND
  )
)

(define-read-only (get-listing (card-id uint))
  (map-get? card-listings card-id)
)

(define-read-only (get-trade-offer (trade-id uint))
  (map-get? trade-offers trade-id)
)

(define-read-only (get-user-card-count (user principal))
  (default-to u0 (map-get? user-card-count user))
)

(define-read-only (is-card-owner (card-id uint) (user principal))
  (match (map-get? cards card-id)
    card (ok (is-eq (get owner card) user))
    ERR_NOT_FOUND
  )
)

(define-read-only (get-platform-fee)
  (var-get platform-fee-percent)
)

(define-read-only (calculate-fee (amount uint))
  (/ (* amount (var-get platform-fee-percent)) u10000)
)

;; Private functions
(define-private (increment-card-nonce)
  (let ((current (var-get card-id-nonce)))
    (var-set card-id-nonce (+ current u1))
    current
  )
)

(define-private (increment-trade-nonce)
  (let ((current (var-get trade-id-nonce)))
    (var-set trade-id-nonce (+ current u1))
    current
  )
)

(define-private (transfer-card-internal (card-id uint) (from principal) (to principal))
  (match (map-get? cards card-id)
    card
      (begin
        (map-set cards card-id (merge card {owner: to}))
        (map-delete user-collection {owner: from, card-id: card-id})
        (map-set user-collection {owner: to, card-id: card-id} true)
        (map-set user-card-count from (- (get-user-card-count from) u1))
        (map-set user-card-count to (+ (get-user-card-count to) u1))
        true
      )
    false
  )
)

;; Public functions
(define-public (mint-card 
  (name (string-ascii 50))
  (rarity (string-ascii 20))
  (edition uint)
  (metadata-uri (string-ascii 256))
)
  (let
    (
      (new-card-id (increment-card-nonce))
      (sender tx-sender)
    )
    (asserts! (> (len name) u0) ERR_INVALID_PARAMS)
    (asserts! (> edition u0) ERR_INVALID_PARAMS)
    (map-set cards new-card-id
      {
        owner: sender,
        name: name,
        rarity: rarity,
        edition: edition,
        created-at: block-height,
        metadata-uri: metadata-uri
      }
    )
    (map-set user-collection {owner: sender, card-id: new-card-id} true)
    (map-set user-card-count sender (+ (get-user-card-count sender) u1))
    (ok new-card-id)
  )
)

(define-public (list-card-for-sale (card-id uint) (price uint))
  (let
    (
      (card (unwrap! (map-get? cards card-id) ERR_NOT_FOUND))
      (sender tx-sender)
    )
    (asserts! (is-eq (get owner card) sender) ERR_UNAUTHORIZED)
    (asserts! (> price u0) ERR_INVALID_PRICE)
    (asserts! (is-none (map-get? card-listings card-id)) ERR_ALREADY_EXISTS)
    (map-set card-listings card-id
      {
        seller: sender,
        price: price,
        listed-at: block-height
      }
    )
    (ok true)
  )
)

(define-public (unlist-card (card-id uint))
  (let
    (
      (listing (unwrap! (map-get? card-listings card-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq (get seller listing) tx-sender) ERR_UNAUTHORIZED)
    (map-delete card-listings card-id)
    (ok true)
  )
)

(define-public (update-listing-price (card-id uint) (new-price uint))
  (let
    (
      (listing (unwrap! (map-get? card-listings card-id) ERR_NOT_FOUND))
    )
    (asserts! (is-eq (get seller listing) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (> new-price u0) ERR_INVALID_PRICE)
    (map-set card-listings card-id (merge listing {price: new-price}))
    (ok true)
  )
)

(define-public (buy-card (card-id uint))
  (let
    (
      (listing (unwrap! (map-get? card-listings card-id) ERR_NOT_FOR_SALE))
      (card (unwrap! (map-get? cards card-id) ERR_NOT_FOUND))
      (buyer tx-sender)
      (seller (get seller listing))
      (price (get price listing))
      (fee (calculate-fee price))
      (seller-amount (- price fee))
    )
    (asserts! (not (is-eq buyer seller)) ERR_UNAUTHORIZED)
    (try! (stx-transfer? seller-amount buyer seller))
    (if (> fee u0)
      (try! (stx-transfer? fee buyer CONTRACT_OWNER))
      true
    )
    (asserts! (transfer-card-internal card-id seller buyer) ERR_TRANSFER_FAILED)
    (map-delete card-listings card-id)
    (ok true)
  )
)

(define-public (create-trade-offer
  (recipient principal)
  (offered-card uint)
  (requested-card uint)
  (expiry-blocks uint)
)
  (let
    (
      (new-trade-id (increment-trade-nonce))
      (sender tx-sender)
      (offered (unwrap! (map-get? cards offered-card) ERR_NOT_FOUND))
      (requested (unwrap! (map-get? cards requested-card) ERR_NOT_FOUND))
    )
    (asserts! (is-eq (get owner offered) sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get owner requested) recipient) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq offered-card requested-card)) ERR_INVALID_PARAMS)
    (asserts! (> expiry-blocks u0) ERR_INVALID_PARAMS)
    (asserts! (is-none (map-get? card-listings offered-card)) ERR_ALREADY_EXISTS)
    (map-set trade-offers new-trade-id
      {
        initiator: sender,
        recipient: recipient,
        offered-card: offered-card,
        requested-card: requested-card,
        status: "pending",
        expires-at: (+ block-height expiry-blocks),
        created-at: block-height
      }
    )
    (ok new-trade-id)
  )
)

(define-public (accept-trade (trade-id uint))
  (let
    (
      (trade (unwrap! (map-get? trade-offers trade-id) ERR_NOT_FOUND))
      (sender tx-sender)
      (initiator (get initiator trade))
      (offered-card (get offered-card trade))
      (requested-card (get requested-card trade))
    )
    (asserts! (is-eq (get recipient trade) sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status trade) "pending") ERR_TRADE_NOT_PENDING)
    (asserts! (< block-height (get expires-at trade)) ERR_TRADE_EXPIRED)
    (asserts! (transfer-card-internal offered-card initiator sender) ERR_TRANSFER_FAILED)
    (asserts! (transfer-card-internal requested-card sender initiator) ERR_TRANSFER_FAILED)
    (map-set trade-offers trade-id (merge trade {status: "completed"}))
    (ok true)
  )
)

(define-public (reject-trade (trade-id uint))
  (let
    (
      (trade (unwrap! (map-get? trade-offers trade-id) ERR_NOT_FOUND))
      (sender tx-sender)
    )
    (asserts! (is-eq (get recipient trade) sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status trade) "pending") ERR_TRADE_NOT_PENDING)
    (map-set trade-offers trade-id (merge trade {status: "rejected"}))
    (ok true)
  )
)

(define-public (cancel-trade (trade-id uint))
  (let
    (
      (trade (unwrap! (map-get? trade-offers trade-id) ERR_NOT_FOUND))
      (sender tx-sender)
    )
    (asserts! (is-eq (get initiator trade) sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status trade) "pending") ERR_TRADE_NOT_PENDING)
    (map-set trade-offers trade-id (merge trade {status: "cancelled"}))
    (ok true)
  )
)

(define-public (transfer-card (card-id uint) (recipient principal))
  (let
    (
      (card (unwrap! (map-get? cards card-id) ERR_NOT_FOUND))
      (sender tx-sender)
    )
    (asserts! (is-eq (get owner card) sender) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq sender recipient)) ERR_INVALID_PARAMS)
    (asserts! (is-none (map-get? card-listings card-id)) ERR_ALREADY_EXISTS)
    (asserts! (transfer-card-internal card-id sender recipient) ERR_TRANSFER_FAILED)
    (ok true)
  )
)

(define-public (burn-card (card-id uint))
  (let
    (
      (card (unwrap! (map-get? cards card-id) ERR_NOT_FOUND))
      (sender tx-sender)
    )
    (asserts! (is-eq (get owner card) sender) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? card-listings card-id)) ERR_ALREADY_EXISTS)
    (map-delete cards card-id)
    (map-delete user-collection {owner: sender, card-id: card-id})
    (map-set user-card-count sender (- (get-user-card-count sender) u1))
    (ok true)
  )
)

(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= new-fee u1000) ERR_INVALID_PARAMS)
    (var-set platform-fee-percent new-fee)
    (ok true)
  )
)