;; title: LiquidBill
;; version: 1.0.0
;; summary: Invoice tokenization system for trading receivables on secondary markets
;; description: LiquidBill allows invoice holders to tokenize their receivables as NFTs,
;;              enabling them to be traded on secondary markets before payment is due.

;; traits
;;

;; token definitions
;; Each invoice is represented as a unique NFT
(define-non-fungible-token invoice uint)

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-token-owner (err u101))
(define-constant err-invoice-not-found (err u102))
(define-constant err-invoice-already-exists (err u103))
(define-constant err-invoice-already-paid (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-payment-failed (err u106))
(define-constant err-unauthorized (err u107))

;; data vars
;;
(define-data-var invoice-id-nonce uint u0)

;; data maps
;;
;; Store invoice details
(define-map invoices
  { invoice-id: uint }
  {
    issuer: principal,          ;; Original invoice creator
    debtor: principal,          ;; Who owes the money
    amount: uint,               ;; Invoice amount in microSTX
    due-date: uint,             ;; Block height when payment is due
    issued-at: uint,            ;; Block height when invoice was created
    paid: bool,                 ;; Payment status
    description: (string-ascii 256)
  }
)

;; Track marketplace listings
(define-map listings
  { invoice-id: uint }
  {
    seller: principal,
    price: uint,
    active: bool
  }
)

;; public functions
;;

;; Create a new invoice token
(define-public (create-invoice (debtor principal) (amount uint) (due-date uint) (description (string-ascii 256)))
  (let
    (
      (new-invoice-id (+ (var-get invoice-id-nonce) u1))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (> due-date block-height) err-invalid-amount)

    ;; Mint the NFT to the invoice creator
    (try! (nft-mint? invoice new-invoice-id tx-sender))

    ;; Store invoice details
    (map-set invoices
      { invoice-id: new-invoice-id }
      {
        issuer: tx-sender,
        debtor: debtor,
        amount: amount,
        due-date: due-date,
        issued-at: block-height,
        paid: false,
        description: description
      }
    )

    ;; Increment the nonce
    (var-set invoice-id-nonce new-invoice-id)

    (ok new-invoice-id)
  )
)

;; Transfer invoice ownership
(define-public (transfer-invoice (invoice-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) err-not-token-owner)
    (try! (nft-transfer? invoice invoice-id sender recipient))
    (ok true)
  )
)

;; List an invoice for sale on the secondary market
(define-public (list-for-sale (invoice-id uint) (price uint))
  (let
    (
      (invoice-owner (unwrap! (nft-get-owner? invoice invoice-id) err-invoice-not-found))
      (invoice-data (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-invoice-not-found))
    )
    (asserts! (is-eq tx-sender invoice-owner) err-not-token-owner)
    (asserts! (> price u0) err-invalid-amount)

    ;; Verify invoice exists and is not paid
    (asserts! (not (get paid invoice-data)) err-invoice-already-paid)

    ;; Create or update listing
    (map-set listings
      { invoice-id: invoice-id }
      {
        seller: tx-sender,
        price: price,
        active: true
      }
    )

    (ok true)
  )
)

;; Cancel a listing
(define-public (cancel-listing (invoice-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings { invoice-id: invoice-id }) err-invoice-not-found))
    )
    (asserts! (is-eq tx-sender (get seller listing)) err-unauthorized)

    (map-set listings
      { invoice-id: invoice-id }
      (merge listing { active: false })
    )

    (ok true)
  )
)

;; Purchase an invoice from the secondary market
(define-public (purchase-invoice (invoice-id uint))
  (let
    (
      (listing (unwrap! (map-get? listings { invoice-id: invoice-id }) err-invoice-not-found))
      (invoice-owner (unwrap! (nft-get-owner? invoice invoice-id) err-invoice-not-found))
      (invoice-data (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-invoice-not-found))
      (price (get price listing))
    )
    ;; Verify listing is active
    (asserts! (get active listing) err-invoice-not-found)

    ;; Verify invoice is not paid
    (asserts! (not (get paid invoice-data)) err-invoice-already-paid)

    ;; Transfer payment from buyer to seller
    (try! (stx-transfer? price tx-sender (get seller listing)))

    ;; Transfer NFT from seller to buyer
    (try! (nft-transfer? invoice invoice-id invoice-owner tx-sender))

    ;; Deactivate the listing
    (map-set listings
      { invoice-id: invoice-id }
      (merge listing { active: false })
    )

    (ok true)
  )
)

;; Mark invoice as paid by the debtor
(define-public (pay-invoice (invoice-id uint))
  (let
    (
      (invoice-data (unwrap! (map-get? invoices { invoice-id: invoice-id }) err-invoice-not-found))
      (current-owner (unwrap! (nft-get-owner? invoice invoice-id) err-invoice-not-found))
      (amount (get amount invoice-data))
    )
    ;; Only the debtor can pay the invoice
    (asserts! (is-eq tx-sender (get debtor invoice-data)) err-unauthorized)

    ;; Verify invoice is not already paid
    (asserts! (not (get paid invoice-data)) err-invoice-already-paid)

    ;; Transfer payment from debtor to current invoice holder
    (try! (stx-transfer? amount tx-sender current-owner))

    ;; Mark invoice as paid
    (map-set invoices
      { invoice-id: invoice-id }
      (merge invoice-data { paid: true })
    )

    ;; Burn the NFT
    (try! (nft-burn? invoice invoice-id current-owner))

    (ok true)
  )
)

;; read only functions
;;

;; Get invoice details
(define-read-only (get-invoice (invoice-id uint))
  (map-get? invoices { invoice-id: invoice-id })
)

;; Get invoice owner
(define-read-only (get-invoice-owner (invoice-id uint))
  (ok (nft-get-owner? invoice invoice-id))
)

;; Get listing details
(define-read-only (get-listing (invoice-id uint))
  (map-get? listings { invoice-id: invoice-id })
)

;; Get current invoice ID nonce
(define-read-only (get-last-invoice-id)
  (ok (var-get invoice-id-nonce))
)

;; Check if invoice is paid
(define-read-only (is-invoice-paid (invoice-id uint))
  (match (map-get? invoices { invoice-id: invoice-id })
    invoice-data (ok (get paid invoice-data))
    err-invoice-not-found
  )
)

;; private functions
;;
