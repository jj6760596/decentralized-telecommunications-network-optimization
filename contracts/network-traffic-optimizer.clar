;; Network Traffic Optimizer Contract
;; Optimizes telecommunications network traffic and routing, manages bandwidth allocation, 
;; coordinates load balancing, minimizes congestion, and maximizes network performance

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-NETWORK (err u101))
(define-constant ERR-INVALID-NODE (err u102))
(define-constant ERR-INSUFFICIENT-BANDWIDTH (err u103))
(define-constant ERR-ROUTE-NOT-FOUND (err u104))
(define-constant ERR-CONGESTION-THRESHOLD-EXCEEDED (err u105))
(define-constant MAX-NETWORK-SIZE u10000)
(define-constant MAX-BANDWIDTH u100000)
(define-constant CONGESTION-THRESHOLD u80)
(define-constant OPTIMIZATION-INTERVAL u3600) ;; 1 hour in seconds

;; Data Maps and Variables
(define-map networks 
  { network-id: uint }
  {
    name: (string-ascii 64),
    total-capacity: uint,
    current-utilization: uint,
    status: (string-ascii 16),
    last-optimized: uint,
    operator: principal
  }
)

(define-map network-nodes
  { network-id: uint, node-id: uint }
  {
    node-type: (string-ascii 16),
    capacity: uint,
    current-load: uint,
    coordinates: { x: uint, y: uint },
    status: (string-ascii 16),
    connections: (list 20 uint)
  }
)

(define-map traffic-flows
  { flow-id: uint }
  {
    source-node: uint,
    destination-node: uint,
    network-id: uint,
    bandwidth-required: uint,
    priority: uint,
    path: (list 10 uint),
    status: (string-ascii 16),
    created-at: uint
  }
)

(define-map bandwidth-allocations
  { network-id: uint, segment-id: uint }
  {
    allocated-bandwidth: uint,
    available-bandwidth: uint,
    utilization-rate: uint,
    last-updated: uint
  }
)

(define-map routing-table
  { source-node: uint, destination-node: uint }
  {
    optimal-path: (list 10 uint),
    path-cost: uint,
    estimated-latency: uint,
    last-calculated: uint
  }
)

(define-map performance-metrics
  { network-id: uint, timestamp: uint }
  {
    throughput: uint,
    latency: uint,
    packet-loss: uint,
    congestion-level: uint,
    optimization-score: uint
  }
)

(define-data-var network-counter uint u0)
(define-data-var flow-counter uint u0)
(define-data-var total-networks uint u0)
(define-data-var global-optimization-enabled bool true)

;; Private Functions
(define-private (is-authorized (operator principal))
  (or (is-eq operator CONTRACT-OWNER)
      (is-eq operator tx-sender)
  )
)

(define-private (calculate-utilization (current-load uint) (capacity uint))
  (if (> capacity u0)
    (/ (* current-load u100) capacity)
    u0
  )
)

(define-private (is-congested (utilization uint))
  (>= utilization CONGESTION-THRESHOLD)
)

(define-private (calculate-path-cost (path (list 10 uint)) (network-id uint))
  (let ((total-cost u0))
    (fold calculate-segment-cost path total-cost)
  )
)

(define-private (calculate-segment-cost (node-id uint) (accumulated-cost uint))
  (+ accumulated-cost u10) ;; Simple cost calculation
)

(define-private (find-optimal-route (source uint) (destination uint) (network-id uint))
  (let ((cached-route (map-get? routing-table { source-node: source, destination-node: destination })))
    (if (is-some cached-route)
      (get optimal-path (unwrap-panic cached-route))
      (list source destination) ;; Simple direct route fallback
    )
  )
)

;; Public Functions

;; Register a new network
(define-public (register-network (network-id uint) (name (string-ascii 64)) (capacity uint) (operator principal))
  (begin
    (asserts! (is-authorized operator) ERR-UNAUTHORIZED)
    (asserts! (< network-id MAX-NETWORK-SIZE) ERR-INVALID-NETWORK)
    (asserts! (is-none (map-get? networks { network-id: network-id })) ERR-INVALID-NETWORK)
    (map-set networks
      { network-id: network-id }
      {
        name: name,
        total-capacity: capacity,
        current-utilization: u0,
        status: "active",
        last-optimized: block-height,
        operator: operator
      }
    )
    (var-set total-networks (+ (var-get total-networks) u1))
    (ok network-id)
  )
)

;; Add a node to a network
(define-public (add-network-node (network-id uint) (node-id uint) (node-type (string-ascii 16)) (capacity uint) (x uint) (y uint))
  (let ((network (map-get? networks { network-id: network-id })))
    (asserts! (is-some network) ERR-INVALID-NETWORK)
    (asserts! (is-authorized (get operator (unwrap-panic network))) ERR-UNAUTHORIZED)
    (map-set network-nodes
      { network-id: network-id, node-id: node-id }
      {
        node-type: node-type,
        capacity: capacity,
        current-load: u0,
        coordinates: { x: x, y: y },
        status: "active",
        connections: (list)
      }
    )
    (ok node-id)
  )
)

;; Create a traffic flow request
(define-public (create-traffic-flow (source-node uint) (destination-node uint) (network-id uint) (bandwidth uint) (priority uint))
  (let ((flow-id (+ (var-get flow-counter) u1))
        (optimal-path (find-optimal-route source-node destination-node network-id)))
    (asserts! (is-some (map-get? networks { network-id: network-id })) ERR-INVALID-NETWORK)
    (asserts! (<= bandwidth MAX-BANDWIDTH) ERR-INSUFFICIENT-BANDWIDTH)
    (map-set traffic-flows
      { flow-id: flow-id }
      {
        source-node: source-node,
        destination-node: destination-node,
        network-id: network-id,
        bandwidth-required: bandwidth,
        priority: priority,
        path: optimal-path,
        status: "pending",
        created-at: block-height
      }
    )
    (var-set flow-counter flow-id)
    (ok flow-id)
  )
)

;; Allocate bandwidth for a network segment
(define-public (allocate-bandwidth (network-id uint) (segment-id uint) (bandwidth uint))
  (let ((network (map-get? networks { network-id: network-id })))
    (asserts! (is-some network) ERR-INVALID-NETWORK)
    (asserts! (is-authorized (get operator (unwrap-panic network))) ERR-UNAUTHORIZED)
    (asserts! (<= bandwidth MAX-BANDWIDTH) ERR-INSUFFICIENT-BANDWIDTH)
    (let ((current-allocation (map-get? bandwidth-allocations { network-id: network-id, segment-id: segment-id }))
          (new-available (if (is-some current-allocation)
                           (- (get available-bandwidth (unwrap-panic current-allocation)) bandwidth)
                           (- MAX-BANDWIDTH bandwidth))))
      (asserts! (>= new-available u0) ERR-INSUFFICIENT-BANDWIDTH)
      (map-set bandwidth-allocations
        { network-id: network-id, segment-id: segment-id }
        {
          allocated-bandwidth: bandwidth,
          available-bandwidth: new-available,
          utilization-rate: (calculate-utilization bandwidth MAX-BANDWIDTH),
          last-updated: block-height
        }
      )
      (ok bandwidth)
    )
  )
)

;; Optimize routing for a specific path
(define-public (optimize-route (source-node uint) (destination-node uint) (network-id uint))
  (let ((network (map-get? networks { network-id: network-id })))
    (asserts! (is-some network) ERR-INVALID-NETWORK)
    (asserts! (is-authorized (get operator (unwrap-panic network))) ERR-UNAUTHORIZED)
    (let ((optimal-path (find-optimal-route source-node destination-node network-id))
          (path-cost (calculate-path-cost optimal-path network-id)))
      (map-set routing-table
        { source-node: source-node, destination-node: destination-node }
        {
          optimal-path: optimal-path,
          path-cost: path-cost,
          estimated-latency: (* path-cost u5),
          last-calculated: block-height
        }
      )
      (ok optimal-path)
    )
  )
)

;; Update network performance metrics
(define-public (update-performance-metrics (network-id uint) (throughput uint) (latency uint) (packet-loss uint))
  (let ((network (map-get? networks { network-id: network-id })))
    (asserts! (is-some network) ERR-INVALID-NETWORK)
    (asserts! (is-authorized (get operator (unwrap-panic network))) ERR-UNAUTHORIZED)
    (let ((congestion-level (calculate-utilization throughput (get total-capacity (unwrap-panic network))))
          (optimization-score (- u100 (+ congestion-level packet-loss))))
      (map-set performance-metrics
        { network-id: network-id, timestamp: block-height }
        {
          throughput: throughput,
          latency: latency,
          packet-loss: packet-loss,
          congestion-level: congestion-level,
          optimization-score: optimization-score
        }
      )
      ;; Update network utilization
      (map-set networks
        { network-id: network-id }
        (merge (unwrap-panic network) { current-utilization: congestion-level, last-optimized: block-height })
      )
      (ok optimization-score)
    )
  )
)

;; Perform network-wide optimization
(define-public (optimize-network (network-id uint))
  (let ((network (map-get? networks { network-id: network-id })))
    (asserts! (is-some network) ERR-INVALID-NETWORK)
    (asserts! (is-authorized (get operator (unwrap-panic network))) ERR-UNAUTHORIZED)
    (asserts! (var-get global-optimization-enabled) ERR-UNAUTHORIZED)
    (let ((current-utilization (get current-utilization (unwrap-panic network))))
      (if (is-congested current-utilization)
        (begin
          ;; Trigger congestion mitigation
          (try! (mitigate-congestion network-id))
          (ok "congestion-mitigated")
        )
        (ok "optimization-completed")
      )
    )
  )
)

;; Mitigate network congestion
(define-public (mitigate-congestion (network-id uint))
  (let ((network (map-get? networks { network-id: network-id })))
    (asserts! (is-some network) ERR-INVALID-NETWORK)
    (asserts! (is-authorized (get operator (unwrap-panic network))) ERR-UNAUTHORIZED)
    ;; Simple congestion mitigation: reduce utilization by 20%
    (let ((current-util (get current-utilization (unwrap-panic network)))
          (target-util (- current-util u20)))
      (map-set networks
        { network-id: network-id }
        (merge (unwrap-panic network) { current-utilization: target-util })
      )
      (ok target-util)
    )
  )
)

;; Read-only Functions

;; Get network information
(define-read-only (get-network-info (network-id uint))
  (map-get? networks { network-id: network-id })
)

;; Get traffic flow details
(define-read-only (get-traffic-flow (flow-id uint))
  (map-get? traffic-flows { flow-id: flow-id })
)

;; Get performance metrics
(define-read-only (get-performance-metrics (network-id uint) (timestamp uint))
  (map-get? performance-metrics { network-id: network-id, timestamp: timestamp })
)

;; Get bandwidth allocation
(define-read-only (get-bandwidth-allocation (network-id uint) (segment-id uint))
  (map-get? bandwidth-allocations { network-id: network-id, segment-id: segment-id })
)

;; Get routing information
(define-read-only (get-route-info (source-node uint) (destination-node uint))
  (map-get? routing-table { source-node: source-node, destination-node: destination-node })
)

;; Get network statistics
(define-read-only (get-network-stats)
  {
    total-networks: (var-get total-networks),
    total-flows: (var-get flow-counter),
    optimization-enabled: (var-get global-optimization-enabled)
  }
)
