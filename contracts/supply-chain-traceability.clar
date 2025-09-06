;; Supply Chain Traceability Contract
;; This contract provides end-to-end traceability for products through the supply chain,
;; tracking checkpoints, handlers, locations, and timestamps for complete transparency.

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u300))
(define-constant ERR-PRODUCT-NOT-FOUND (err u301))
(define-constant ERR-CHECKPOINT-NOT-FOUND (err u302))
(define-constant ERR-INVALID-CHECKPOINT-DATA (err u303))
(define-constant ERR-HANDLER-NOT-AUTHORIZED (err u304))
(define-constant ERR-CHECKPOINT-ALREADY-EXISTS (err u305))
(define-constant ERR-INVALID-LOCATION (err u306))
(define-constant ERR-INVALID-PRODUCT-ID (err u307))
(define-constant ERR-JOURNEY-COMPLETE (err u308))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)

;; Journey status constants
(define-constant STATUS-IN-TRANSIT u0)
(define-constant STATUS-AT-CHECKPOINT u1)
(define-constant STATUS-DELIVERED u2)
(define-constant STATUS-RETURNED u3)

;; Data structures for supply chain tracking
(define-map product-journeys
  { product-id: (string-ascii 64) }
  {
    origin-location: (string-ascii 128),
    destination-location: (string-ascii 128),
    current-location: (string-ascii 128),
    current-handler: principal,
    journey-status: uint,
    checkpoint-count: uint,
    journey-start: uint,
    last-updated: uint,
    is-active: bool
  }
)

(define-map checkpoints
  { product-id: (string-ascii 64), checkpoint-id: uint }
  {
    location: (string-ascii 128),
    handler: principal,
    handler-organization: (string-ascii 256),
    timestamp: uint,
    checkpoint-type: (string-ascii 32), ;; manufacturing, warehouse, transport, retail, etc.
    temperature: (optional uint),        ;; For temperature-sensitive products
    humidity: (optional uint),          ;; Humidity percentage
    condition-notes: (string-ascii 512),
    next-destination: (string-ascii 128),
    estimated-arrival: uint,
    verification-hash: (string-ascii 64),
    verified-by: (optional principal)
  }
)

(define-map authorized-handlers
  { handler: principal }
  {
    organization-name: (string-ascii 256),
    handler-type: (string-ascii 64), ;; manufacturer, distributor, retailer, transporter
    authorized-by: principal,
    authorization-date: uint,
    is-active: bool,
    checkpoints-added: uint,
    authorized-locations: (list 10 (string-ascii 128))
  }
)

(define-map checkpoint-verifications
  { product-id: (string-ascii 64), checkpoint-id: uint, verifier: principal }
  {
    verification-timestamp: uint,
    verification-result: bool,
    verification-notes: (string-ascii 256),
    risk-assessment: uint ;; 0-100 risk score
  }
)

(define-map product-alerts
  { product-id: (string-ascii 64), alert-id: uint }
  {
    alert-type: (string-ascii 32), ;; delay, temperature, damage, security
    alert-message: (string-ascii 512),
    location: (string-ascii 128),
    handler: principal,
    timestamp: uint,
    severity: uint, ;; 1-5 severity level
    resolved: bool
  }
)

;; Global tracking variables
(define-data-var total-journeys uint u0)
(define-data-var total-checkpoints uint u0)
(define-data-var next-checkpoint-id uint u1)
(define-data-var next-alert-id uint u1)

;; Private helper functions

;; Generate next checkpoint ID for a product
(define-private (get-next-checkpoint-id (product-id (string-ascii 64)))
  (match (map-get? product-journeys { product-id: product-id })
    journey-data (+ (get checkpoint-count journey-data) u1)
    u1
  )
)

;; Generate next alert ID
(define-private (get-next-alert-id)
  (let
    ((current-id (var-get next-alert-id)))
    (var-set next-alert-id (+ current-id u1))
    current-id
  )
)

;; Validate location format (non-empty, reasonable length)
(define-private (is-valid-location (location (string-ascii 128)))
  (and
    (> (len location) u0)
    (<= (len location) u128)
  )
)

;; Check if handler is authorized
(define-private (is-authorized-handler (handler principal))
  (match (map-get? authorized-handlers { handler: handler })
    handler-data (get is-active handler-data)
    false
  )
)

;; Check if handler is authorized for specific location
(define-private (is-handler-authorized-for-location
  (handler principal)
  (location (string-ascii 128))
)
  (match (map-get? authorized-handlers { handler: handler })
    handler-data
    (or
      (is-some (index-of (get authorized-locations handler-data) location))
      (is-eq (len (get authorized-locations handler-data)) u0) ;; No location restrictions
    )
    false
  )
)

;; Calculate risk score based on checkpoint data
(define-private (calculate-risk-score
  (temperature (optional uint))
  (humidity (optional uint))
  (time-delay uint)
)
  (let
    (
      (temp-risk (match temperature
                   temp-value (if (or (< temp-value u0) (> temp-value u35)) u30 u0)
                   u0))
      (humidity-risk (match humidity
                       humid-value (if (> humid-value u80) u20 u0)
                       u0))
      (delay-risk (if (> time-delay u24) u25 u0)) ;; 24 hours delay threshold
    )
    (+ temp-risk humidity-risk delay-risk)
  )
)

;; Public functions

;; Authorize supply chain handler
(define-public (authorize-handler
  (handler principal)
  (organization-name (string-ascii 256))
  (handler-type (string-ascii 64))
  (authorized-locations (list 10 (string-ascii 128)))
)
  (if (not (is-eq tx-sender CONTRACT-OWNER))
    ERR-UNAUTHORIZED
    (begin
      (map-set authorized-handlers
        { handler: handler }
        {
          organization-name: organization-name,
          handler-type: handler-type,
          authorized-by: tx-sender,
          authorization-date: block-height,
          is-active: true,
          checkpoints-added: u0,
          authorized-locations: authorized-locations
        }
      )
      (print {
        event: "handler-authorized",
        handler: handler,
        organization: organization-name,
        type: handler-type,
        block: block-height
      })
      (ok handler)
    )
  )
)

;; Start a new product journey
(define-public (start-journey
  (product-id (string-ascii 64))
  (origin-location (string-ascii 128))
  (destination-location (string-ascii 128))
)
  (let
    ((handler tx-sender))
    (if (not (is-authorized-handler handler))
      ERR-UNAUTHORIZED
      (if (not (and (is-valid-location origin-location) (is-valid-location destination-location)))
        ERR-INVALID-LOCATION
        (if (is-some (map-get? product-journeys { product-id: product-id }))
          ERR-CHECKPOINT-ALREADY-EXISTS
          (begin
            (map-set product-journeys
              { product-id: product-id }
              {
                origin-location: origin-location,
                destination-location: destination-location,
                current-location: origin-location,
                current-handler: handler,
                journey-status: STATUS-IN-TRANSIT,
                checkpoint-count: u0,
                journey-start: block-height,
                last-updated: block-height,
                is-active: true
              }
            )
            (var-set total-journeys (+ (var-get total-journeys) u1))
            (print {
              event: "journey-started",
              product-id: product-id,
              origin: origin-location,
              destination: destination-location,
              handler: handler,
              block: block-height
            })
            (ok product-id)
          )
        )
      )
    )
  )
)

;; Add checkpoint to product journey
(define-public (add-checkpoint
  (product-id (string-ascii 64))
  (location (string-ascii 128))
  (handler-organization (string-ascii 256))
  (checkpoint-type (string-ascii 32))
  (temperature (optional uint))
  (humidity (optional uint))
  (condition-notes (string-ascii 512))
  (next-destination (string-ascii 128))
  (estimated-arrival uint)
)
  (let
    ((handler tx-sender))
    (if (not (is-authorized-handler handler))
      ERR-UNAUTHORIZED
      (if (not (is-handler-authorized-for-location handler location))
        ERR-UNAUTHORIZED
        (match (map-get? product-journeys { product-id: product-id })
          journey-data
          (if (not (get is-active journey-data))
            ERR-JOURNEY-COMPLETE
            (let
              ((checkpoint-id (get-next-checkpoint-id product-id))
               (verification-hash (concat product-id location))
               (risk-score (calculate-risk-score temperature humidity (- block-height (get last-updated journey-data)))))
              ;; Add checkpoint
              (map-set checkpoints
                { product-id: product-id, checkpoint-id: checkpoint-id }
                {
                  location: location,
                  handler: handler,
                  handler-organization: handler-organization,
                  timestamp: block-height,
                  checkpoint-type: checkpoint-type,
                  temperature: temperature,
                  humidity: humidity,
                  condition-notes: condition-notes,
                  next-destination: next-destination,
                  estimated-arrival: estimated-arrival,
                  verification-hash: (unwrap-panic (as-max-len? verification-hash u64)),
                  verified-by: none
                }
              )
              ;; Update journey
              (map-set product-journeys
                { product-id: product-id }
                (merge journey-data {
                  current-location: location,
                  current-handler: handler,
                  checkpoint-count: (+ (get checkpoint-count journey-data) u1),
                  last-updated: block-height,
                  journey-status: (if (is-eq location (get destination-location journey-data))
                                   STATUS-DELIVERED
                                   STATUS-AT-CHECKPOINT)
                })
              )
              ;; Update handler stats
              (match (map-get? authorized-handlers { handler: handler })
                handler-data
                (map-set authorized-handlers
                  { handler: handler }
                  (merge handler-data { checkpoints-added: (+ (get checkpoints-added handler-data) u1) })
                )
                false
              )
              ;; Update global counters
              (var-set total-checkpoints (+ (var-get total-checkpoints) u1))
              ;; Create alert if high risk
              (if (>= risk-score u50)
                (let
                  ((alert-id (get-next-alert-id)))
                  (map-set product-alerts
                    { product-id: product-id, alert-id: alert-id }
                    {
                      alert-type: "risk",
                      alert-message: "High risk conditions detected",
                      location: location,
                      handler: handler,
                      timestamp: block-height,
                      severity: (/ risk-score u20),
                      resolved: false
                    }
                  )
                  true
                )
                false
              )
              (print {
                event: "checkpoint-added",
                product-id: product-id,
                checkpoint-id: checkpoint-id,
                location: location,
                handler: handler,
                risk-score: risk-score,
                block: block-height
              })
              (ok checkpoint-id)
            )
          )
          ERR-PRODUCT-NOT-FOUND
        )
      )
    )
  )
)

;; Verify checkpoint authenticity
(define-public (verify-checkpoint
  (product-id (string-ascii 64))
  (checkpoint-id uint)
  (verification-notes (string-ascii 256))
)
  (let
    ((verifier tx-sender))
    (match (map-get? checkpoints { product-id: product-id, checkpoint-id: checkpoint-id })
      checkpoint-data
      (begin
        (map-set checkpoint-verifications
          { product-id: product-id, checkpoint-id: checkpoint-id, verifier: verifier }
          {
            verification-timestamp: block-height,
            verification-result: true,
            verification-notes: verification-notes,
            risk-assessment: u0
          }
        )
        ;; Update checkpoint with verifier
        (map-set checkpoints
          { product-id: product-id, checkpoint-id: checkpoint-id }
          (merge checkpoint-data { verified-by: (some verifier) })
        )
        (print {
          event: "checkpoint-verified",
          product-id: product-id,
          checkpoint-id: checkpoint-id,
          verifier: verifier,
          block: block-height
        })
        (ok true)
      )
      ERR-CHECKPOINT-NOT-FOUND
    )
  )
)

;; Complete product journey
(define-public (complete-journey (product-id (string-ascii 64)))
  (let
    ((handler tx-sender))
    (match (map-get? product-journeys { product-id: product-id })
      journey-data
      (if (not (is-eq handler (get current-handler journey-data)))
        ERR-UNAUTHORIZED
        (begin
          (map-set product-journeys
            { product-id: product-id }
            (merge journey-data {
              journey-status: STATUS-DELIVERED,
              is-active: false,
              last-updated: block-height
            })
          )
          (print {
            event: "journey-completed",
            product-id: product-id,
            handler: handler,
            total-checkpoints: (get checkpoint-count journey-data),
            block: block-height
          })
          (ok true)
        )
      )
      ERR-PRODUCT-NOT-FOUND
    )
  )
)

;; Read-only functions

;; Get complete product journey information
(define-read-only (get-product-journey (product-id (string-ascii 64)))
  (map-get? product-journeys { product-id: product-id })
)

;; Get specific checkpoint details
(define-read-only (get-checkpoint
  (product-id (string-ascii 64))
  (checkpoint-id uint)
)
  (map-get? checkpoints { product-id: product-id, checkpoint-id: checkpoint-id })
)

;; Get handler information
(define-read-only (get-handler-info (handler principal))
  (map-get? authorized-handlers { handler: handler })
)

;; Get checkpoint verification details
(define-read-only (get-checkpoint-verification
  (product-id (string-ascii 64))
  (checkpoint-id uint)
  (verifier principal)
)
  (map-get? checkpoint-verifications
    { product-id: product-id, checkpoint-id: checkpoint-id, verifier: verifier }
  )
)

;; Get product alerts
(define-read-only (get-product-alert
  (product-id (string-ascii 64))
  (alert-id uint)
)
  (map-get? product-alerts { product-id: product-id, alert-id: alert-id })
)

;; Get current location of product
(define-read-only (get-current-location (product-id (string-ascii 64)))
  (match (map-get? product-journeys { product-id: product-id })
    journey-data (some (get current-location journey-data))
    none
  )
)

;; Get journey status
(define-read-only (get-journey-status (product-id (string-ascii 64)))
  (match (map-get? product-journeys { product-id: product-id })
    journey-data (some (get journey-status journey-data))
    none
  )
)

;; Check if journey is complete
(define-read-only (is-journey-complete (product-id (string-ascii 64)))
  (match (map-get? product-journeys { product-id: product-id })
    journey-data (not (get is-active journey-data))
    false
  )
)

;; Get total checkpoints for a product
(define-read-only (get-checkpoint-count (product-id (string-ascii 64)))
  (match (map-get? product-journeys { product-id: product-id })
    journey-data (get checkpoint-count journey-data)
    u0
  )
)

;; Get global statistics
(define-read-only (get-traceability-stats)
  {
    total-journeys: (var-get total-journeys),
    total-checkpoints: (var-get total-checkpoints),
    next-checkpoint-id: (var-get next-checkpoint-id),
    next-alert-id: (var-get next-alert-id)
  }
)

;; Get journey duration (in blocks)
(define-read-only (get-journey-duration (product-id (string-ascii 64)))
  (match (map-get? product-journeys { product-id: product-id })
    journey-data (- (get last-updated journey-data) (get journey-start journey-data))
    u0
  )
)
