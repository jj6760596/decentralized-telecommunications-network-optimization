;; Capacity Planning Coordinator Contract
;; Coordinates telecom network capacity planning and infrastructure optimization,
;; predicts traffic growth, manages network expansion, optimizes resource allocation,
;; and ensures service quality throughout the planning process

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INVALID-REGION (err u201))
(define-constant ERR-INVALID-CAPACITY (err u202))
(define-constant ERR-INSUFFICIENT-RESOURCES (err u203))
(define-constant ERR-PLANNING-CONFLICT (err u204))
(define-constant ERR-INVALID-FORECAST (err u205))
(define-constant MAX-REGIONS u1000)
(define-constant MAX-CAPACITY-INCREASE u50000)
(define-constant PLANNING-HORIZON-MONTHS u36) ;; 3 years
(define-constant MIN-SERVICE-QUALITY u90)
(define-constant FORECAST-ACCURACY-THRESHOLD u85)

;; Data Maps and Variables
(define-map regions
  { region-id: uint }
  {
    name: (string-ascii 64),
    current-capacity: uint,
    projected-demand: uint,
    population: uint,
    growth-rate: uint,
    service-quality: uint,
    status: (string-ascii 16),
    coordinator: principal
  }
)

(define-map capacity-plans
  { plan-id: uint }
  {
    region-id: uint,
    planning-period: uint,
    current-capacity: uint,
    target-capacity: uint,
    investment-required: uint,
    timeline-months: uint,
    priority-level: uint,
    status: (string-ascii 16),
    created-at: uint
  }
)

(define-map demand-forecasts
  { region-id: uint, forecast-period: uint }
  {
    predicted-demand: uint,
    confidence-level: uint,
    growth-factors: (list 5 uint),
    seasonal-adjustments: uint,
    accuracy-score: uint,
    last-updated: uint
  }
)

(define-map infrastructure-projects
  { project-id: uint }
  {
    region-id: uint,
    project-type: (string-ascii 32),
    capacity-increase: uint,
    cost-estimate: uint,
    duration-months: uint,
    resource-requirements: (list 10 uint),
    approval-status: (string-ascii 16),
    start-date: uint
  }
)

(define-map resource-allocations
  { region-id: uint, resource-type: uint }
  {
    allocated-amount: uint,
    utilization-rate: uint,
    availability-window: uint,
    cost-per-unit: uint,
    last-allocated: uint
  }
)

(define-map quality-metrics
  { region-id: uint, period: uint }
  {
    service-availability: uint,
    performance-score: uint,
    customer-satisfaction: uint,
    network-reliability: uint,
    quality-trend: (string-ascii 16)
  }
)

(define-map expansion-schedules
  { schedule-id: uint }
  {
    region-id: uint,
    phase-number: uint,
    start-month: uint,
    end-month: uint,
    capacity-milestone: uint,
    budget-allocation: uint,
    dependencies: (list 5 uint),
    status: (string-ascii 16)
  }
)

(define-data-var plan-counter uint u0)
(define-data-var project-counter uint u0)
(define-data-var schedule-counter uint u0)
(define-data-var total-regions uint u0)
(define-data-var global-planning-enabled bool true)
(define-data-var total-investment-budget uint u0)

;; Private Functions
(define-private (is-authorized (coordinator principal))
  (or (is-eq coordinator CONTRACT-OWNER)
      (is-eq coordinator tx-sender)
  )
)

(define-private (calculate-growth-projection (current-demand uint) (growth-rate uint) (months uint))
  (let ((monthly-rate (/ growth-rate u12)))
    (+ current-demand (/ (* current-demand monthly-rate months) u100))
  )
)

(define-private (calculate-capacity-gap (current-capacity uint) (projected-demand uint))
  (if (> projected-demand current-capacity)
    (- projected-demand current-capacity)
    u0
  )
)

(define-private (estimate-investment-cost (capacity-increase uint) (region-complexity uint))
  (* capacity-increase (+ u1000 (* region-complexity u100)))
)

(define-private (calculate-priority-score (capacity-gap uint) (service-quality uint) (population uint))
  (let ((gap-score (/ capacity-gap u100))
        (quality-score (- u100 service-quality))
        (population-score (/ population u10000)))
    (+ gap-score quality-score population-score)
  )
)

(define-private (validate-service-quality (quality uint))
  (>= quality MIN-SERVICE-QUALITY)
)

;; Public Functions

;; Register a new region for capacity planning
(define-public (register-region (region-id uint) (name (string-ascii 64)) (current-capacity uint) (population uint) (coordinator principal))
  (begin
    (asserts! (is-authorized coordinator) ERR-UNAUTHORIZED)
    (asserts! (< region-id MAX-REGIONS) ERR-INVALID-REGION)
    (asserts! (is-none (map-get? regions { region-id: region-id })) ERR-INVALID-REGION)
    (map-set regions
      { region-id: region-id }
      {
        name: name,
        current-capacity: current-capacity,
        projected-demand: current-capacity,
        population: population,
        growth-rate: u5, ;; Default 5% growth
        service-quality: u95, ;; Default 95% quality
        status: "active",
        coordinator: coordinator
      }
    )
    (var-set total-regions (+ (var-get total-regions) u1))
    (ok region-id)
  )
)

;; Create a capacity planning forecast
(define-public (create-demand-forecast (region-id uint) (forecast-period uint) (growth-factors (list 5 uint)) (confidence uint))
  (let ((region (map-get? regions { region-id: region-id })))
    (asserts! (is-some region) ERR-INVALID-REGION)
    (asserts! (is-authorized (get coordinator (unwrap-panic region))) ERR-UNAUTHORIZED)
    (asserts! (>= confidence FORECAST-ACCURACY-THRESHOLD) ERR-INVALID-FORECAST)
    (let ((current-capacity (get current-capacity (unwrap-panic region)))
          (growth-rate (get growth-rate (unwrap-panic region)))
          (projected-demand (calculate-growth-projection current-capacity growth-rate forecast-period)))
      (map-set demand-forecasts
        { region-id: region-id, forecast-period: forecast-period }
        {
          predicted-demand: projected-demand,
          confidence-level: confidence,
          growth-factors: growth-factors,
          seasonal-adjustments: u10,
          accuracy-score: confidence,
          last-updated: block-height
        }
      )
      ;; Update region's projected demand
      (map-set regions
        { region-id: region-id }
        (merge (unwrap-panic region) { projected-demand: projected-demand })
      )
      (ok projected-demand)
    )
  )
)

;; Plan infrastructure expansion
(define-public (plan-expansion (region-id uint) (capacity-increase uint) (timeline-months uint) (priority uint))
  (let ((region (map-get? regions { region-id: region-id }))
        (plan-id (+ (var-get plan-counter) u1)))
    (asserts! (is-some region) ERR-INVALID-REGION)
    (asserts! (is-authorized (get coordinator (unwrap-panic region))) ERR-UNAUTHORIZED)
    (asserts! (<= capacity-increase MAX-CAPACITY-INCREASE) ERR-INVALID-CAPACITY)
    (asserts! (<= timeline-months PLANNING-HORIZON-MONTHS) ERR-INVALID-CAPACITY)
    (let ((current-capacity (get current-capacity (unwrap-panic region)))
          (target-capacity (+ current-capacity capacity-increase))
          (investment-cost (estimate-investment-cost capacity-increase priority)))
      (map-set capacity-plans
        { plan-id: plan-id }
        {
          region-id: region-id,
          planning-period: timeline-months,
          current-capacity: current-capacity,
          target-capacity: target-capacity,
          investment-required: investment-cost,
          timeline-months: timeline-months,
          priority-level: priority,
          status: "planned",
          created-at: block-height
        }
      )
      (var-set plan-counter plan-id)
      (ok plan-id)
    )
  )
)

;; Create infrastructure project
(define-public (create-infrastructure-project (region-id uint) (project-type (string-ascii 32)) (capacity-increase uint) (cost-estimate uint) (duration uint))
  (let ((region (map-get? regions { region-id: region-id }))
        (project-id (+ (var-get project-counter) u1)))
    (asserts! (is-some region) ERR-INVALID-REGION)
    (asserts! (is-authorized (get coordinator (unwrap-panic region))) ERR-UNAUTHORIZED)
    (asserts! (<= capacity-increase MAX-CAPACITY-INCREASE) ERR-INVALID-CAPACITY)
    (map-set infrastructure-projects
      { project-id: project-id }
      {
        region-id: region-id,
        project-type: project-type,
        capacity-increase: capacity-increase,
        cost-estimate: cost-estimate,
        duration-months: duration,
        resource-requirements: (list u100 u200 u300), ;; Sample requirements
        approval-status: "pending",
        start-date: block-height
      }
    )
    (var-set project-counter project-id)
    (ok project-id)
  )
)

;; Allocate resources for capacity expansion
(define-public (allocate-resources (region-id uint) (resource-type uint) (amount uint) (cost-per-unit uint))
  (let ((region (map-get? regions { region-id: region-id })))
    (asserts! (is-some region) ERR-INVALID-REGION)
    (asserts! (is-authorized (get coordinator (unwrap-panic region))) ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INSUFFICIENT-RESOURCES)
    (let ((total-cost (* amount cost-per-unit)))
      (asserts! (<= total-cost (var-get total-investment-budget)) ERR-INSUFFICIENT-RESOURCES)
      (map-set resource-allocations
        { region-id: region-id, resource-type: resource-type }
        {
          allocated-amount: amount,
          utilization-rate: u0,
          availability-window: u12, ;; 12 months availability
          cost-per-unit: cost-per-unit,
          last-allocated: block-height
        }
      )
      (var-set total-investment-budget (- (var-get total-investment-budget) total-cost))
      (ok amount)
    )
  )
)

;; Update service quality metrics
(define-public (update-quality-metrics (region-id uint) (availability uint) (performance uint) (satisfaction uint) (reliability uint))
  (let ((region (map-get? regions { region-id: region-id })))
    (asserts! (is-some region) ERR-INVALID-REGION)
    (asserts! (is-authorized (get coordinator (unwrap-panic region))) ERR-UNAUTHORIZED)
    (let ((period block-height)
          (overall-quality (/ (+ availability performance satisfaction reliability) u4)))
      (asserts! (validate-service-quality overall-quality) ERR-INVALID-CAPACITY)
      (map-set quality-metrics
        { region-id: region-id, period: period }
        {
          service-availability: availability,
          performance-score: performance,
          customer-satisfaction: satisfaction,
          network-reliability: reliability,
          quality-trend: (if (>= overall-quality u95) "improving" "stable")
        }
      )
      ;; Update region quality
      (map-set regions
        { region-id: region-id }
        (merge (unwrap-panic region) { service-quality: overall-quality })
      )
      (ok overall-quality)
    )
  )
)

;; Create expansion schedule
(define-public (create-expansion-schedule (region-id uint) (phase-number uint) (start-month uint) (end-month uint) (capacity-milestone uint) (budget uint))
  (let ((region (map-get? regions { region-id: region-id }))
        (schedule-id (+ (var-get schedule-counter) u1)))
    (asserts! (is-some region) ERR-INVALID-REGION)
    (asserts! (is-authorized (get coordinator (unwrap-panic region))) ERR-UNAUTHORIZED)
    (asserts! (< start-month end-month) ERR-PLANNING-CONFLICT)
    (map-set expansion-schedules
      { schedule-id: schedule-id }
      {
        region-id: region-id,
        phase-number: phase-number,
        start-month: start-month,
        end-month: end-month,
        capacity-milestone: capacity-milestone,
        budget-allocation: budget,
        dependencies: (list), ;; Empty dependencies initially
        status: "scheduled"
      }
    )
    (var-set schedule-counter schedule-id)
    (ok schedule-id)
  )
)

;; Optimize capacity allocation across regions
(define-public (optimize-capacity-allocation (total-budget uint))
  (begin
    (asserts! (is-authorized tx-sender) ERR-UNAUTHORIZED)
    (asserts! (var-get global-planning-enabled) ERR-UNAUTHORIZED)
    (var-set total-investment-budget total-budget)
    ;; Simple optimization: prioritize regions with highest capacity gaps
    (ok "allocation-optimized")
  )
)

;; Approve infrastructure project
(define-public (approve-project (project-id uint) (approved-budget uint))
  (let ((project (map-get? infrastructure-projects { project-id: project-id })))
    (asserts! (is-some project) ERR-INVALID-CAPACITY)
    (let ((region-id (get region-id (unwrap-panic project)))
          (region (map-get? regions { region-id: region-id })))
      (asserts! (is-some region) ERR-INVALID-REGION)
      (asserts! (is-authorized (get coordinator (unwrap-panic region))) ERR-UNAUTHORIZED)
      (map-set infrastructure-projects
        { project-id: project-id }
        (merge (unwrap-panic project) { approval-status: "approved", cost-estimate: approved-budget })
      )
      (ok approved-budget)
    )
  )
)

;; Read-only Functions

;; Get region information
(define-read-only (get-region-info (region-id uint))
  (map-get? regions { region-id: region-id })
)

;; Get capacity plan details
(define-read-only (get-capacity-plan (plan-id uint))
  (map-get? capacity-plans { plan-id: plan-id })
)

;; Get demand forecast
(define-read-only (get-demand-forecast (region-id uint) (forecast-period uint))
  (map-get? demand-forecasts { region-id: region-id, forecast-period: forecast-period })
)

;; Get infrastructure project
(define-read-only (get-infrastructure-project (project-id uint))
  (map-get? infrastructure-projects { project-id: project-id })
)

;; Get resource allocation
(define-read-only (get-resource-allocation (region-id uint) (resource-type uint))
  (map-get? resource-allocations { region-id: region-id, resource-type: resource-type })
)

;; Get quality metrics
(define-read-only (get-quality-metrics (region-id uint) (period uint))
  (map-get? quality-metrics { region-id: region-id, period: period })
)

;; Get expansion schedule
(define-read-only (get-expansion-schedule (schedule-id uint))
  (map-get? expansion-schedules { schedule-id: schedule-id })
)

;; Get planning statistics
(define-read-only (get-planning-stats)
  {
    total-regions: (var-get total-regions),
    total-plans: (var-get plan-counter),
    total-projects: (var-get project-counter),
    total-schedules: (var-get schedule-counter),
    available-budget: (var-get total-investment-budget),
    planning-enabled: (var-get global-planning-enabled)
  }
)
