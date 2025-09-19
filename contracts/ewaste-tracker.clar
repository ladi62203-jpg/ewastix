;; Ewastix - E-Waste Disposal Tracker Contract
;; Core system for tracking electronic waste disposal and recycling with immutable logs

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u101))
(define-constant ERR-DEVICE-NOT-FOUND (err u102))
(define-constant ERR-DEVICE-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-STATUS (err u104))
(define-constant ERR-INVALID-RECYCLER (err u105))
(define-constant ERR-INVALID-RECOVERY-RATE (err u106))
(define-constant ERR-ALREADY-PROCESSED (err u107))
(define-constant ERR-INVALID-PARAMETERS (err u108))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-DEVICES u100000)
(define-constant MAX-RECOVERY-RATE u100)
(define-constant MIN-SERIAL-LENGTH u5)
(define-constant MAX-SERIAL-LENGTH u32)

;; Device category constants
(define-constant CATEGORY-SMARTPHONE u1)
(define-constant CATEGORY-LAPTOP u2)
(define-constant CATEGORY-DESKTOP u3)
(define-constant CATEGORY-TABLET u4)
(define-constant CATEGORY-TV u5)
(define-constant CATEGORY-APPLIANCE u6)
(define-constant CATEGORY-OTHER u7)

;; Processing stage constants  
(define-constant STAGE-REGISTERED u0)
(define-constant STAGE-COLLECTED u1)
(define-constant STAGE-TRANSPORTED u2)
(define-constant STAGE-PROCESSING u3)
(define-constant STAGE-DISASSEMBLED u4)
(define-constant STAGE-RECYCLED u5)
(define-constant STAGE-COMPLETED u6)

;; Material type constants
(define-constant MATERIAL-GOLD u1)
(define-constant MATERIAL-SILVER u2)
(define-constant MATERIAL-COPPER u3)
(define-constant MATERIAL-ALUMINUM u4)
(define-constant MATERIAL-STEEL u5)
(define-constant MATERIAL-PLASTIC u6)
(define-constant MATERIAL-RARE-EARTH u7)

;; Data variables
(define-data-var total-devices uint u0)
(define-data-var total-completed uint u0)
(define-data-var total-weight-processed uint u0)
(define-data-var system-initialized bool false)

;; Electronic device tracking
(define-map devices
  (string-ascii 32) ;; device-id
  {
    category: uint,
    manufacturer: (string-ascii 64),
    model: (string-ascii 64),
    serial-number: (string-ascii 32),
    weight-kg: uint,
    registration-date: uint,
    owner: principal,
    current-stage: uint,
    assigned-recycler: (optional principal),
    completion-date: uint,
    estimated-value: uint,
    hazardous-materials: bool
  }
)

;; Disposal process tracking
(define-map disposal-records
  (string-ascii 32) ;; device-id
  {
    collection-date: uint,
    collection-location: (string-ascii 128),
    transport-date: uint,
    processing-start: uint,
    processing-end: uint,
    recycler-id: principal,
    processing-method: (string-ascii 64),
    compliance-verified: bool,
    inspector-notes: (string-ascii 256)
  }
)

;; Material recovery tracking
(define-map material-recovery
  (string-ascii 32) ;; device-id
  {
    materials-recovered: (list 10 uint),
    recovery-percentages: (list 10 uint),
    total-recovery-rate: uint,
    valuable-materials-weight: uint,
    hazardous-materials-weight: uint,
    landfill-waste-weight: uint,
    carbon-offset: uint,
    recovery-date: uint
  }
)

;; Environmental impact tracking
(define-map environmental-impact
  (string-ascii 32) ;; device-id
  {
    carbon-footprint-saved: uint,
    energy-consumption: uint,
    water-usage: uint,
    toxic-materials-handled: uint,
    recycling-efficiency: uint,
    environmental-benefit-score: uint,
    sustainability-rating: uint,
    impact-calculation-date: uint
  }
)

;; Device status history
(define-map status-history
  { device-id: (string-ascii 32), stage: uint }
  {
    timestamp: uint,
    updated-by: principal,
    location: (string-ascii 128),
    notes: (string-ascii 256),
    verification-code: (string-ascii 16)
  }
)

;; Administrative permissions
(define-map admin-permissions
  principal
  {
    can-register: bool,
    can-update: bool,
    can-verify: bool,
    permission-level: uint
  }
)

;; Public statistics
(define-map monthly-stats
  uint ;; month-year (YYYYMM)
  {
    devices-processed: uint,
    total-weight: uint,
    recovery-rate: uint,
    carbon-saved: uint,
    recyclers-active: uint,
    compliance-rate: uint
  }
)

;; Initialize contract owner with admin permissions
(map-set admin-permissions CONTRACT-OWNER
  {
    can-register: true,
    can-update: true,
    can-verify: true,
    permission-level: u5
  }
)

;; Private helper functions

;; Check if user has admin permission
(define-private (is-admin (user principal))
  (match (map-get? admin-permissions user)
    perms (get can-register perms)
    false
  )
)

;; Check if device exists
(define-private (device-exists (device-id (string-ascii 32)))
  (is-some (map-get? devices device-id))
)

;; Validate device category
(define-private (valid-category (category uint))
  (and (>= category CATEGORY-SMARTPHONE) (<= category CATEGORY-OTHER))
)

;; Validate processing stage
(define-private (valid-stage (stage uint))
  (and (>= stage STAGE-REGISTERED) (<= stage STAGE-COMPLETED))
)

;; Calculate environmental benefit score
(define-private (calculate-benefit-score (recovery-rate uint) (weight uint) (hazardous bool))
  (let (
    (base-score (* recovery-rate weight))
    (hazard-bonus (if hazardous u50 u0))
  )
    (+ base-score hazard-bonus)
  )
)

;; Generate verification code
(define-private (generate-verification-code (device-id (string-ascii 32)) (stage uint))
  (let (
    (hash-input (concat (concat device-id "-") (int-to-ascii stage)))
  )
    "VERIFIED" ;; Simplified for demo - would use proper hash in production
  )
)

;; Update monthly statistics
(define-private (update-monthly-stats (month-year uint))
  (let (
    (current-stats (default-to 
      { devices-processed: u0, total-weight: u0, recovery-rate: u0, 
        carbon-saved: u0, recyclers-active: u0, compliance-rate: u0 }
      (map-get? monthly-stats month-year)
    ))
  )
    (map-set monthly-stats month-year
      (merge current-stats
        {
          devices-processed: (+ (get devices-processed current-stats) u1),
          total-weight: (+ (get total-weight current-stats) u1)
        }
      )
    )
  )
)

;; Public functions

;; Register electronic device for disposal
(define-public (register-device
  (device-id (string-ascii 32))
  (category uint)
  (manufacturer (string-ascii 64))
  (model (string-ascii 64))
  (serial-number (string-ascii 32))
  (weight-kg uint)
  (estimated-value uint)
  (hazardous-materials bool)
)
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (not (device-exists device-id)) ERR-DEVICE-ALREADY-EXISTS)
    (asserts! (valid-category category) ERR-INVALID-PARAMETERS)
    (asserts! (< (var-get total-devices) MAX-DEVICES) ERR-INVALID-PARAMETERS)
    (asserts! (and (>= (len serial-number) MIN-SERIAL-LENGTH) 
                   (<= (len serial-number) MAX-SERIAL-LENGTH)) ERR-INVALID-PARAMETERS)
    
    ;; Register the device
    (map-set devices device-id
      {
        category: category,
        manufacturer: manufacturer,
        model: model,
        serial-number: serial-number,
        weight-kg: weight-kg,
        registration-date: stacks-block-height,
        owner: tx-sender,
        current-stage: STAGE-REGISTERED,
        assigned-recycler: none,
        completion-date: u0,
        estimated-value: estimated-value,
        hazardous-materials: hazardous-materials
      }
    )
    
    ;; Record initial status
    (map-set status-history 
      { device-id: device-id, stage: STAGE-REGISTERED }
      {
        timestamp: stacks-block-height,
        updated-by: tx-sender,
        location: "Registration Center",
        notes: "Device registered for disposal",
        verification-code: (generate-verification-code device-id STAGE-REGISTERED)
      }
    )
    
    (var-set total-devices (+ (var-get total-devices) u1))
    (ok device-id)
  )
)

;; Update disposal processing stage
(define-public (update-disposal-status
  (device-id (string-ascii 32))
  (new-stage uint)
  (recycler-id principal)
  (location (string-ascii 128))
  (notes (string-ascii 256))
)
  (let (
    (device (unwrap! (map-get? devices device-id) ERR-DEVICE-NOT-FOUND))
    (current-stage (get current-stage device))
  )
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (valid-stage new-stage) ERR-INVALID-STATUS)
    (asserts! (> new-stage current-stage) ERR-INVALID-STATUS)
    
    ;; Update device status
    (map-set devices device-id
      (merge device
        {
          current-stage: new-stage,
          assigned-recycler: (some recycler-id),
          completion-date: (if (is-eq new-stage STAGE-COMPLETED) 
                              stacks-block-height 
                              (get completion-date device))
        }
      )
    )
    
    ;; Record status change
    (map-set status-history
      { device-id: device-id, stage: new-stage }
      {
        timestamp: stacks-block-height,
        updated-by: tx-sender,
        location: location,
        notes: notes,
        verification-code: (generate-verification-code device-id new-stage)
      }
    )
    
    ;; Update completion counter if completed
    (if (is-eq new-stage STAGE-COMPLETED)
      (var-set total-completed (+ (var-get total-completed) u1))
      true
    )
    
    (ok true)
  )
)

;; Record material recovery details
(define-public (record-material-recovery
  (device-id (string-ascii 32))
  (materials-recovered (list 10 uint))
  (recovery-percentages (list 10 uint))
  (total-recovery-rate uint)
  (valuable-materials-weight uint)
  (hazardous-materials-weight uint)
  (carbon-offset uint)
)
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (device-exists device-id) ERR-DEVICE-NOT-FOUND)
    (asserts! (<= total-recovery-rate MAX-RECOVERY-RATE) ERR-INVALID-RECOVERY-RATE)
    
    ;; Record material recovery data
    (map-set material-recovery device-id
      {
        materials-recovered: materials-recovered,
        recovery-percentages: recovery-percentages,
        total-recovery-rate: total-recovery-rate,
        valuable-materials-weight: valuable-materials-weight,
        hazardous-materials-weight: hazardous-materials-weight,
        landfill-waste-weight: (if (> valuable-materials-weight hazardous-materials-weight)
                                 (- valuable-materials-weight hazardous-materials-weight)
                                 u0),
        carbon-offset: carbon-offset,
        recovery-date: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Record environmental impact
(define-public (record-environmental-impact
  (device-id (string-ascii 32))
  (carbon-footprint-saved uint)
  (energy-consumption uint)
  (water-usage uint)
  (toxic-materials-handled uint)
)
  (let (
    (device (unwrap! (map-get? devices device-id) ERR-DEVICE-NOT-FOUND))
    (recovery (map-get? material-recovery device-id))
    (recovery-rate (match recovery rec (get total-recovery-rate rec) u0))
    (benefit-score (calculate-benefit-score recovery-rate 
                                           (get weight-kg device) 
                                           (get hazardous-materials device)))
  )
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    
    (map-set environmental-impact device-id
      {
        carbon-footprint-saved: carbon-footprint-saved,
        energy-consumption: energy-consumption,
        water-usage: water-usage,
        toxic-materials-handled: toxic-materials-handled,
        recycling-efficiency: recovery-rate,
        environmental-benefit-score: benefit-score,
        sustainability-rating: (if (> recovery-rate u75) u5 
                               (if (> recovery-rate u50) u4 
                               (if (> recovery-rate u25) u3 u2))),
        impact-calculation-date: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Grant admin permissions
(define-public (grant-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set admin-permissions new-admin
      {
        can-register: true,
        can-update: true,
        can-verify: true,
        permission-level: u3
      }
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get device information
(define-read-only (get-device-info (device-id (string-ascii 32)))
  (map-get? devices device-id)
)

;; Get disposal record
(define-read-only (get-disposal-record (device-id (string-ascii 32)))
  (map-get? disposal-records device-id)
)

;; Get material recovery data
(define-read-only (get-material-recovery (device-id (string-ascii 32)))
  (map-get? material-recovery device-id)
)

;; Get environmental impact
(define-read-only (get-environmental-impact (device-id (string-ascii 32)))
  (map-get? environmental-impact device-id)
)

;; Get device status history
(define-read-only (get-status-history (device-id (string-ascii 32)) (stage uint))
  (map-get? status-history { device-id: device-id, stage: stage })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-devices: (var-get total-devices),
    total-completed: (var-get total-completed),
    total-weight-processed: (var-get total-weight-processed),
    completion-rate: (if (> (var-get total-devices) u0)
                      (/ (* (var-get total-completed) u100) (var-get total-devices))
                      u0),
    system-initialized: (var-get system-initialized)
  }
)

;; Get monthly statistics
(define-read-only (get-monthly-stats (month-year uint))
  (map-get? monthly-stats month-year)
)

;; Check device status
(define-read-only (get-device-status (device-id (string-ascii 32)))
  (match (map-get? devices device-id)
    device
      (some {
        device-id: device-id,
        current-stage: (get current-stage device),
        completion-date: (get completion-date device),
        assigned-recycler: (get assigned-recycler device),
        registration-date: (get registration-date device)
      })
    none
  )
)

;; Get devices by category
(define-read-only (get-category-stats (category uint))
  ;; This would require iteration in a real implementation
  ;; For now, return placeholder data
  {
    category: category,
    total-devices: u0,
    completed-devices: u0,
    average-recovery-rate: u0
  }
)

;; Initialize system
(define-public (initialize-system)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (var-get system-initialized)) ERR-ALREADY-PROCESSED)
    
    (var-set system-initialized true)
    (ok true)
  )
)

