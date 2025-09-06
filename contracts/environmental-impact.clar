;; Environmental Impact Tracking Contract
;; This contract tracks and reports environmental impact metrics for products
;; throughout their lifecycle, including carbon footprint, water usage, and energy consumption.

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-PRODUCT-NOT-FOUND (err u201))
(define-constant ERR-INVALID-IMPACT-DATA (err u202))
(define-constant ERR-REPORTER-NOT-AUTHORIZED (err u203))
(define-constant ERR-IMPACT-ALREADY-EXISTS (err u204))
(define-constant ERR-INVALID-BATCH-ID (err u205))
(define-constant ERR-INSUFFICIENT-DATA (err u206))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)

;; Sustainability thresholds (per unit)
(define-constant MAX-CARBON-FOOTPRINT u1000) ;; kg CO2 per unit
(define-constant MAX-WATER-USAGE u50000) ;; liters per unit
(define-constant MAX-ENERGY-CONSUMPTION u500) ;; kWh per unit

;; Data structures for environmental impact tracking
(define-map product-environmental-impact
  { product-id: (string-ascii 64) }
  {
    carbon-footprint: uint,     ;; kg CO2 equivalent
    water-usage: uint,          ;; liters
    energy-consumption: uint,   ;; kWh
    renewable-energy-percentage: uint, ;; percentage (0-100)
    waste-generated: uint,      ;; kg
    recyclable-materials: uint, ;; percentage (0-100)
    sustainability-score: uint, ;; score (0-100)
    last-updated: uint,
    reporter: principal,
    impact-stage: (string-ascii 32) ;; production, transport, usage, disposal
  }
)

(define-map batch-environmental-impact
  { batch-id: (string-ascii 64) }
  {
    total-carbon-footprint: uint,
    total-water-usage: uint,
    total-energy-consumption: uint,
    product-count: uint,
    average-sustainability-score: uint,
    batch-creation-date: uint,
    reporter: principal
  }
)

(define-map authorized-reporters
  { reporter: principal }
  {
    organization-name: (string-ascii 256),
    authorized-by: principal,
    authorization-date: uint,
    is-active: bool,
    report-count: uint
  }
)

(define-map impact-history
  { product-id: (string-ascii 64), update-id: uint }
  {
    previous-carbon: uint,
    previous-water: uint,
    previous-energy: uint,
    previous-score: uint,
    updated-by: principal,
    update-timestamp: uint,
    reason: (string-ascii 256)
  }
)

;; Global tracking variables
(define-data-var total-products-tracked uint u0)
(define-data-var total-carbon-footprint uint u0)
(define-data-var total-water-usage uint u0)
(define-data-var total-energy-consumption uint u0)
(define-data-var next-update-id uint u1)

;; Private helper functions

;; Calculate sustainability score based on environmental metrics
(define-private (calculate-sustainability-score
  (carbon-footprint uint)
  (water-usage uint)
  (energy-consumption uint)
  (renewable-percentage uint)
  (recyclable-percentage uint)
)
  (let
    (
      (carbon-score (if (<= carbon-footprint (/ MAX-CARBON-FOOTPRINT u2))
                     u30
                     (if (<= carbon-footprint MAX-CARBON-FOOTPRINT)
                      u15
                      u0)))
      (water-score (if (<= water-usage (/ MAX-WATER-USAGE u2))
                    u25
                    (if (<= water-usage MAX-WATER-USAGE)
                     u12
                     u0)))
      (energy-score (if (<= energy-consumption (/ MAX-ENERGY-CONSUMPTION u2))
                     u25
                     (if (<= energy-consumption MAX-ENERGY-CONSUMPTION)
                      u12
                      u0)))
      (renewable-score (/ renewable-percentage u10)) ;; max 10 points
      (recyclable-score (/ recyclable-percentage u10)) ;; max 10 points
    )
    (+ carbon-score water-score energy-score renewable-score recyclable-score)
  )
)

;; Validate environmental impact data
(define-private (is-valid-impact-data
  (carbon-footprint uint)
  (water-usage uint)
  (energy-consumption uint)
  (renewable-percentage uint)
  (recyclable-percentage uint)
)
  (and
    (> carbon-footprint u0)
    (> water-usage u0)
    (> energy-consumption u0)
    (<= renewable-percentage u100)
    (<= recyclable-percentage u100)
  )
)

;; Check if reporter is authorized
(define-private (is-authorized-reporter (reporter principal))
  (match (map-get? authorized-reporters { reporter: reporter })
    reporter-data (get is-active reporter-data)
    false
  )
)

;; Generate next update ID
(define-private (get-next-update-id)
  (let
    ((current-id (var-get next-update-id)))
    (var-set next-update-id (+ current-id u1))
    current-id
  )
)

;; Public functions

;; Authorize environmental impact reporter (admin only)
(define-public (authorize-reporter
  (reporter principal)
  (organization-name (string-ascii 256))
)
  (if (not (is-eq tx-sender CONTRACT-OWNER))
    ERR-UNAUTHORIZED
    (begin
      (map-set authorized-reporters
        { reporter: reporter }
        {
          organization-name: organization-name,
          authorized-by: tx-sender,
          authorization-date: block-height,
          is-active: true,
          report-count: u0
        }
      )
      (print {
        event: "reporter-authorized",
        reporter: reporter,
        organization: organization-name,
        block: block-height
      })
      (ok reporter)
    )
  )
)

;; Record environmental impact for a product
(define-public (record-impact
  (product-id (string-ascii 64))
  (carbon-footprint uint)
  (water-usage uint)
  (energy-consumption uint)
  (renewable-energy-percentage uint)
  (waste-generated uint)
  (recyclable-materials uint)
  (impact-stage (string-ascii 32))
)
  (let
    ((reporter tx-sender))
    (if (not (is-authorized-reporter reporter))
      ERR-UNAUTHORIZED
      (if (not (is-valid-impact-data carbon-footprint water-usage energy-consumption renewable-energy-percentage recyclable-materials))
        ERR-INVALID-IMPACT-DATA
        (let
          ((sustainability-score (calculate-sustainability-score carbon-footprint water-usage energy-consumption renewable-energy-percentage recyclable-materials)))
          ;; Check if updating existing data
          (match (map-get? product-environmental-impact { product-id: product-id })
            existing-impact
            ;; Update existing impact data and record history
            (let
              ((update-id (get-next-update-id)))
              ;; Record previous values in history
              (map-set impact-history
                { product-id: product-id, update-id: update-id }
                {
                  previous-carbon: (get carbon-footprint existing-impact),
                  previous-water: (get water-usage existing-impact),
                  previous-energy: (get energy-consumption existing-impact),
                  previous-score: (get sustainability-score existing-impact),
                  updated-by: reporter,
                  update-timestamp: block-height,
                  reason: "Impact data updated"
                }
              )
              ;; Update with new values
              (map-set product-environmental-impact
                { product-id: product-id }
                {
                  carbon-footprint: carbon-footprint,
                  water-usage: water-usage,
                  energy-consumption: energy-consumption,
                  renewable-energy-percentage: renewable-energy-percentage,
                  waste-generated: waste-generated,
                  recyclable-materials: recyclable-materials,
                  sustainability-score: sustainability-score,
                  last-updated: block-height,
                  reporter: reporter,
                  impact-stage: impact-stage
                }
              )
            )
            ;; Create new impact record
            (begin
              (map-set product-environmental-impact
                { product-id: product-id }
                {
                  carbon-footprint: carbon-footprint,
                  water-usage: water-usage,
                  energy-consumption: energy-consumption,
                  renewable-energy-percentage: renewable-energy-percentage,
                  waste-generated: waste-generated,
                  recyclable-materials: recyclable-materials,
                  sustainability-score: sustainability-score,
                  last-updated: block-height,
                  reporter: reporter,
                  impact-stage: impact-stage
                }
              )
              ;; Update global counters
              (var-set total-products-tracked (+ (var-get total-products-tracked) u1))
            )
          )
          ;; Update global environmental totals
          (var-set total-carbon-footprint (+ (var-get total-carbon-footprint) carbon-footprint))
          (var-set total-water-usage (+ (var-get total-water-usage) water-usage))
          (var-set total-energy-consumption (+ (var-get total-energy-consumption) energy-consumption))
          ;; Update reporter count
          (match (map-get? authorized-reporters { reporter: reporter })
            reporter-data
            (map-set authorized-reporters
              { reporter: reporter }
              (merge reporter-data { report-count: (+ (get report-count reporter-data) u1) })
            )
            false
          )
          (print {
            event: "impact-recorded",
            product-id: product-id,
            reporter: reporter,
            carbon-footprint: carbon-footprint,
            sustainability-score: sustainability-score,
            block: block-height
          })
          (ok sustainability-score)
        )
      )
    )
  )
)

;; Record batch environmental impact
(define-public (record-batch-impact
  (batch-id (string-ascii 64))
  (batch-carbon-footprint uint)
  (batch-water-usage uint)
  (batch-energy-consumption uint)
  (product-count uint)
)
  (let
    ((reporter tx-sender))
    (if (not (is-authorized-reporter reporter))
      ERR-UNAUTHORIZED
      (if (is-eq product-count u0)
        ERR-INVALID-IMPACT-DATA
        (let
          ((average-score (/ (+ (/ batch-carbon-footprint product-count)
                               (/ batch-water-usage product-count)
                               (/ batch-energy-consumption product-count)) u3)))
          (map-set batch-environmental-impact
            { batch-id: batch-id }
            {
              total-carbon-footprint: batch-carbon-footprint,
              total-water-usage: batch-water-usage,
              total-energy-consumption: batch-energy-consumption,
              product-count: product-count,
              average-sustainability-score: average-score,
              batch-creation-date: block-height,
              reporter: reporter
            }
          )
          (print {
            event: "batch-impact-recorded",
            batch-id: batch-id,
            product-count: product-count,
            total-carbon: batch-carbon-footprint,
            reporter: reporter,
            block: block-height
          })
          (ok batch-id)
        )
      )
    )
  )
)

;; Read-only functions

;; Get product environmental impact
(define-read-only (get-product-impact (product-id (string-ascii 64)))
  (map-get? product-environmental-impact { product-id: product-id })
)

;; Get batch environmental impact
(define-read-only (get-batch-impact (batch-id (string-ascii 64)))
  (map-get? batch-environmental-impact { batch-id: batch-id })
)

;; Get reporter information
(define-read-only (get-reporter-info (reporter principal))
  (map-get? authorized-reporters { reporter: reporter })
)

;; Get impact history for a product
(define-read-only (get-impact-history (product-id (string-ascii 64)) (update-id uint))
  (map-get? impact-history { product-id: product-id, update-id: update-id })
)

;; Calculate average carbon footprint per product
(define-read-only (get-average-carbon-footprint)
  (let
    ((total-products (var-get total-products-tracked)))
    (if (is-eq total-products u0)
      u0
      (/ (var-get total-carbon-footprint) total-products)
    )
  )
)

;; Calculate average water usage per product
(define-read-only (get-average-water-usage)
  (let
    ((total-products (var-get total-products-tracked)))
    (if (is-eq total-products u0)
      u0
      (/ (var-get total-water-usage) total-products)
    )
  )
)

;; Calculate average energy consumption per product
(define-read-only (get-average-energy-consumption)
  (let
    ((total-products (var-get total-products-tracked)))
    (if (is-eq total-products u0)
      u0
      (/ (var-get total-energy-consumption) total-products)
    )
  )
)

;; Get total environmental impact across all products
(define-read-only (get-total-environmental-impact)
  {
    total-carbon-footprint: (var-get total-carbon-footprint),
    total-water-usage: (var-get total-water-usage),
    total-energy-consumption: (var-get total-energy-consumption),
    products-tracked: (var-get total-products-tracked)
  }
)

;; Check if product meets sustainability standards
(define-read-only (meets-sustainability-standards (product-id (string-ascii 64)))
  (match (map-get? product-environmental-impact { product-id: product-id })
    impact-data (>= (get sustainability-score impact-data) u60) ;; 60% threshold
    false
  )
)

;; Get sustainability grade for a product (A-F)
(define-read-only (get-sustainability-grade (product-id (string-ascii 64)))
  (match (map-get? product-environmental-impact { product-id: product-id })
    impact-data
    (let
      ((score (get sustainability-score impact-data)))
      (if (>= score u90) "A"
        (if (>= score u80) "B"
          (if (>= score u70) "C"
            (if (>= score u60) "D"
              "F")))))
    "N/A"
  )
)
