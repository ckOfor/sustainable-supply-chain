;; Product Authenticity and Anti-Counterfeiting Contract
;; This contract provides a secure system for product registration, verification,
;; and authenticity checking to combat counterfeiting in supply chains.

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-PRODUCT-NOT-FOUND (err u101))
(define-constant ERR-PRODUCT-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-OWNER (err u103))
(define-constant ERR-TRANSFER-FAILED (err u104))
(define-constant ERR-INVALID-PRODUCT-ID (err u105))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)

;; Data structures
(define-map products
  { product-id: (string-ascii 64) }
  {
    manufacturer: principal,
    product-name: (string-ascii 256),
    manufacture-date: uint,
    batch-number: (string-ascii 64),
    current-owner: principal,
    is-authentic: bool,
    verification-count: uint,
    created-at: uint
  }
)

(define-map manufacturers
  { manufacturer: principal }
  {
    name: (string-ascii 256),
    is-verified: bool,
    registration-date: uint,
    product-count: uint
  }
)

(define-map product-verifications
  { product-id: (string-ascii 64), verifier: principal, verification-id: uint }
  {
    verified-at: uint,
    verification-result: bool,
    notes: (string-ascii 512)
  }
)

;; Global counters
(define-data-var next-verification-id uint u1)
(define-data-var total-products uint u0)
(define-data-var total-verifications uint u0)

;; Private helper functions

;; Generate unique verification ID
(define-private (get-next-verification-id)
  (let
    ((current-id (var-get next-verification-id)))
    (var-set next-verification-id (+ current-id u1))
    current-id
  )
)

;; Validate product ID format (non-empty, reasonable length)
(define-private (is-valid-product-id (product-id (string-ascii 64)))
  (and
    (> (len product-id) u0)
    (<= (len product-id) u64)
  )
)

;; Check if manufacturer is registered and verified
(define-private (is-verified-manufacturer (manufacturer principal))
  (match (map-get? manufacturers { manufacturer: manufacturer })
    manufacturer-data (get is-verified manufacturer-data)
    false
  )
)

;; Public functions

;; Register a new manufacturer
(define-public (register-manufacturer (name (string-ascii 256)))
  (let
    ((manufacturer tx-sender))
    (if (is-some (map-get? manufacturers { manufacturer: manufacturer }))
      ERR-PRODUCT-ALREADY-EXISTS
      (begin
        (map-set manufacturers
          { manufacturer: manufacturer }
          {
            name: name,
            is-verified: false,
            registration-date: block-height,
            product-count: u0
          }
        )
        (print {
          event: "manufacturer-registered",
          manufacturer: manufacturer,
          name: name,
          block: block-height
        })
        (ok manufacturer)
      )
    )
  )
)

;; Verify a manufacturer (admin only)
(define-public (verify-manufacturer (manufacturer principal))
  (if (not (is-eq tx-sender CONTRACT-OWNER))
    ERR-UNAUTHORIZED
    (match (map-get? manufacturers { manufacturer: manufacturer })
      manufacturer-data
      (begin
        (map-set manufacturers
          { manufacturer: manufacturer }
          (merge manufacturer-data { is-verified: true })
        )
        (print {
          event: "manufacturer-verified",
          manufacturer: manufacturer,
          verifier: tx-sender,
          block: block-height
        })
        (ok true)
      )
      ERR-PRODUCT-NOT-FOUND
    )
  )
)

;; Register a new authentic product (manufacturer only)
(define-public (register-product
  (product-id (string-ascii 64))
  (product-name (string-ascii 256))
  (batch-number (string-ascii 64))
)
  (let
    ((manufacturer tx-sender))
    (if (not (is-valid-product-id product-id))
      ERR-INVALID-PRODUCT-ID
      (if (not (is-verified-manufacturer manufacturer))
        ERR-UNAUTHORIZED
        (if (is-some (map-get? products { product-id: product-id }))
          ERR-PRODUCT-ALREADY-EXISTS
          (begin
            ;; Register the product
            (map-set products
              { product-id: product-id }
              {
                manufacturer: manufacturer,
                product-name: product-name,
                manufacture-date: block-height,
                batch-number: batch-number,
                current-owner: manufacturer,
                is-authentic: true,
                verification-count: u0,
                created-at: block-height
              }
            )
            ;; Update manufacturer product count
            (match (map-get? manufacturers { manufacturer: manufacturer })
              manufacturer-data
              (map-set manufacturers
                { manufacturer: manufacturer }
                (merge manufacturer-data { product-count: (+ (get product-count manufacturer-data) u1) })
              )
              false
            )
            ;; Update global counter
            (var-set total-products (+ (var-get total-products) u1))
            (print {
              event: "product-registered",
              product-id: product-id,
              manufacturer: manufacturer,
              product-name: product-name,
              block: block-height
            })
            (ok product-id)
          )
        )
      )
    )
  )
)

;; Verify product authenticity
(define-public (verify-authenticity
  (product-id (string-ascii 64))
  (notes (string-ascii 512))
)
  (match (map-get? products { product-id: product-id })
    product-data
    (let
      ((verification-id (get-next-verification-id))
       (verifier tx-sender))
      ;; Record verification attempt
      (map-set product-verifications
        { product-id: product-id, verifier: verifier, verification-id: verification-id }
        {
          verified-at: block-height,
          verification-result: (get is-authentic product-data),
          notes: notes
        }
      )
      ;; Update product verification count
      (map-set products
        { product-id: product-id }
        (merge product-data { verification-count: (+ (get verification-count product-data) u1) })
      )
      ;; Update global verification counter
      (var-set total-verifications (+ (var-get total-verifications) u1))
      (print {
        event: "product-verified",
        product-id: product-id,
        verifier: verifier,
        verification-id: verification-id,
        is-authentic: (get is-authentic product-data),
        block: block-height
      })
      (ok (get is-authentic product-data))
    )
    ERR-PRODUCT-NOT-FOUND
  )
)

;; Transfer product ownership
(define-public (transfer-ownership
  (product-id (string-ascii 64))
  (new-owner principal)
)
  (match (map-get? products { product-id: product-id })
    product-data
    (if (not (is-eq tx-sender (get current-owner product-data)))
      ERR-INVALID-OWNER
      (begin
        (map-set products
          { product-id: product-id }
          (merge product-data { current-owner: new-owner })
        )
        (print {
          event: "ownership-transferred",
          product-id: product-id,
          from: tx-sender,
          to: new-owner,
          block: block-height
        })
        (ok new-owner)
      )
    )
    ERR-PRODUCT-NOT-FOUND
  )
)

;; Mark product as counterfeit (admin only)
(define-public (mark-counterfeit (product-id (string-ascii 64)))
  (if (not (is-eq tx-sender CONTRACT-OWNER))
    ERR-UNAUTHORIZED
    (match (map-get? products { product-id: product-id })
      product-data
      (begin
        (map-set products
          { product-id: product-id }
          (merge product-data { is-authentic: false })
        )
        (print {
          event: "product-marked-counterfeit",
          product-id: product-id,
          admin: tx-sender,
          block: block-height
        })
        (ok true)
      )
      ERR-PRODUCT-NOT-FOUND
    )
  )
)

;; Read-only functions

;; Get product information
(define-read-only (get-product-info (product-id (string-ascii 64)))
  (map-get? products { product-id: product-id })
)

;; Get manufacturer information
(define-read-only (get-manufacturer-info (manufacturer principal))
  (map-get? manufacturers { manufacturer: manufacturer })
)

;; Get verification details
(define-read-only (get-verification
  (product-id (string-ascii 64))
  (verifier principal)
  (verification-id uint)
)
  (map-get? product-verifications
    { product-id: product-id, verifier: verifier, verification-id: verification-id }
  )
)

;; Check if product is authentic
(define-read-only (is-authentic (product-id (string-ascii 64)))
  (match (map-get? products { product-id: product-id })
    product-data (get is-authentic product-data)
    false
  )
)

;; Get total registered products
(define-read-only (get-total-products)
  (var-get total-products)
)

;; Get total verifications performed
(define-read-only (get-total-verifications)
  (var-get total-verifications)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)
