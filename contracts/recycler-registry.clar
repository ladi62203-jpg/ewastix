;; Ewastix - Recycler Registry Contract
;; Recycling facility management and certification system

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u201))
(define-constant ERR-RECYCLER-NOT-FOUND (err u202))
(define-constant ERR-RECYCLER-EXISTS (err u203))
(define-constant ERR-INVALID-CERTIFICATION (err u204))
(define-constant ERR-CERTIFICATION-EXPIRED (err u205))
(define-constant ERR-INVALID-CAPACITY (err u206))
(define-constant ERR-INVALID-PARAMETERS (err u207))
(define-constant ERR-INSUFFICIENT-RATING (err u208))

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-RECYCLERS u1000)
(define-constant MIN-RATING u1)
(define-constant MAX-RATING u5)
(define-constant CERTIFICATION-DURATION u525600) ;; ~1 year in blocks
(define-constant MIN-CAPACITY u100)
(define-constant MAX-CAPACITY u100000)

;; Certification type constants
(define-constant CERT-ISO14001 u1) ;; Environmental Management
(define-constant CERT-R2 u2) ;; Responsible Recycling
(define-constant CERT-E-STEWARDS u3) ;; E-Stewards Certification
(define-constant CERT-WEEE u4) ;; Waste Electrical and Electronic Equipment
(define-constant CERT-EPA u5) ;; EPA Certification

;; Facility type constants
(define-constant FACILITY-COLLECTION u1)
(define-constant FACILITY-PROCESSING u2)
(define-constant FACILITY-REFURBISHMENT u3)
(define-constant FACILITY-MATERIALS-RECOVERY u4)
(define-constant FACILITY-SECURE-DESTRUCTION u5)

;; Status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-SUSPENDED u2)
(define-constant STATUS-UNDER-REVIEW u3)
(define-constant STATUS-REVOKED u4)

;; Data variables
(define-data-var total-recyclers uint u0)
(define-data-var certified-recyclers uint u0)
(define-data-var system-initialized bool false)
(define-data-var next-audit-date uint u0)

;; Recycling facility information
(define-map recyclers
  principal ;; recycler-id
  {
    facility-name: (string-ascii 128),
    license-number: (string-ascii 32),
    facility-type: uint,
    location: (string-ascii 128),
    contact-info: (string-ascii 256),
    processing-capacity: uint,
    current-load: uint,
    registration-date: uint,
    status: uint,
    certifications: (list 10 uint),
    specializations: (list 10 uint)
  }
)

;; Certification tracking
(define-map certifications
  { recycler: principal, cert-type: uint }
  {
    certification-body: (string-ascii 64),
    issue-date: uint,
    expiry-date: uint,
    certificate-number: (string-ascii 32),
    verification-status: bool,
    last-audit: uint,
    audit-score: uint,
    renewal-required: bool
  }
)

;; Performance metrics
(define-map recycler-performance
  principal ;; recycler-id
  {
    total-devices-processed: uint,
    total-weight-processed: uint,
    average-recovery-rate: uint,
    processing-time-avg: uint,
    compliance-score: uint,
    customer-satisfaction: uint,
    environmental-impact-score: uint,
    last-performance-update: uint
  }
)

;; Audit and compliance tracking
(define-map audit-records
  { recycler: principal, audit-date: uint }
  {
    auditor: principal,
    audit-type: uint,
    compliance-rating: uint,
    findings: (string-ascii 512),
    corrective-actions: (string-ascii 512),
    follow-up-required: bool,
    follow-up-date: uint,
    certification-impact: bool
  }
)

;; Processing capabilities
(define-map processing-capabilities
  principal ;; recycler-id
  {
    accepts-smartphones: bool,
    accepts-computers: bool,
    accepts-tvs: bool,
    accepts-appliances: bool,
    accepts-batteries: bool,
    accepts-hazardous: bool,
    secure-data-destruction: bool,
    on-site-processing: bool,
    pickup-service: bool,
    bulk-processing: bool
  }
)

;; Service areas and logistics
(define-map service-areas
  principal ;; recycler-id
  {
    primary-region: (string-ascii 64),
    service-radius: uint,
    pickup-locations: (list 20 (string-ascii 64)),
    delivery-options: (list 5 uint),
    operating-hours: (string-ascii 64),
    weekend-service: bool,
    emergency-service: bool
  }
)

;; Registry administrators
(define-map registry-admins
  principal
  {
    can-register: bool,
    can-certify: bool,
    can-audit: bool,
    can-suspend: bool,
    admin-level: uint
  }
)

;; Initialize contract owner with full admin permissions
(map-set registry-admins CONTRACT-OWNER
  {
    can-register: true,
    can-certify: true,
    can-audit: true,
    can-suspend: true,
    admin-level: u5
  }
)

;; Private helper functions

;; Check if user has admin permission
(define-private (is-admin (user principal))
  (match (map-get? registry-admins user)
    admin (get can-register admin)
    false
  )
)

;; Check if recycler exists
(define-private (recycler-exists (recycler-id principal))
  (is-some (map-get? recyclers recycler-id))
)

;; Validate facility type
(define-private (valid-facility-type (facility-type uint))
  (and (>= facility-type FACILITY-COLLECTION) (<= facility-type FACILITY-SECURE-DESTRUCTION))
)

;; Validate certification type
(define-private (valid-certification-type (cert-type uint))
  (and (>= cert-type CERT-ISO14001) (<= cert-type CERT-EPA))
)

;; Check if certification is still valid
(define-private (is-certification-valid (recycler principal) (cert-type uint))
  (match (map-get? certifications { recycler: recycler, cert-type: cert-type })
    cert (> (get expiry-date cert) stacks-block-height)
    false
  )
)

;; Calculate overall performance score
(define-private (calculate-performance-score 
  (recovery-rate uint) 
  (compliance uint) 
  (satisfaction uint)
)
  (/ (+ (+ (* recovery-rate u4) (* compliance u3)) (* satisfaction u3)) u10)
)

;; Update recycler capacity utilization
(define-private (update-capacity-utilization (recycler-id principal) (load-change int))
  (match (map-get? recyclers recycler-id)
    recycler-data
      (let (
        (current-load (get current-load recycler-data))
        (new-load 
          (if (> load-change 0)
            (+ current-load (to-uint load-change))
            (if (>= current-load (to-uint (- 0 load-change)))
              (- current-load (to-uint (- 0 load-change)))
              u0
            )
          )
        )
      )
        (map-set recyclers recycler-id
          (merge recycler-data { current-load: new-load })
        )
      )
    false
  )
)

;; Public functions

;; Register new recycling facility
(define-public (register-recycler
  (recycler-id principal)
  (facility-name (string-ascii 128))
  (license-number (string-ascii 32))
  (facility-type uint)
  (location (string-ascii 128))
  (contact-info (string-ascii 256))
  (processing-capacity uint)
  (specializations (list 10 uint))
)
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (not (recycler-exists recycler-id)) ERR-RECYCLER-EXISTS)
    (asserts! (valid-facility-type facility-type) ERR-INVALID-PARAMETERS)
    (asserts! (< (var-get total-recyclers) MAX-RECYCLERS) ERR-INVALID-CAPACITY)
    (asserts! (and (>= processing-capacity MIN-CAPACITY) 
                   (<= processing-capacity MAX-CAPACITY)) ERR-INVALID-CAPACITY)
    
    ;; Register the recycling facility
    (map-set recyclers recycler-id
      {
        facility-name: facility-name,
        license-number: license-number,
        facility-type: facility-type,
        location: location,
        contact-info: contact-info,
        processing-capacity: processing-capacity,
        current-load: u0,
        registration-date: stacks-block-height,
        status: STATUS-ACTIVE,
        certifications: (list),
        specializations: specializations
      }
    )
    
    ;; Initialize performance metrics
    (map-set recycler-performance recycler-id
      {
        total-devices-processed: u0,
        total-weight-processed: u0,
        average-recovery-rate: u0,
        processing-time-avg: u0,
        compliance-score: u0,
        customer-satisfaction: u0,
        environmental-impact-score: u0,
        last-performance-update: stacks-block-height
      }
    )
    
    (var-set total-recyclers (+ (var-get total-recyclers) u1))
    (ok recycler-id)
  )
)

;; Add certification to recycler
(define-public (add-certification
  (recycler-id principal)
  (cert-type uint)
  (certification-body (string-ascii 64))
  (certificate-number (string-ascii 32))
  (issue-date uint)
  (validity-period uint)
)
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (recycler-exists recycler-id) ERR-RECYCLER-NOT-FOUND)
    (asserts! (valid-certification-type cert-type) ERR-INVALID-CERTIFICATION)
    
    ;; Add certification record
    (map-set certifications 
      { recycler: recycler-id, cert-type: cert-type }
      {
        certification-body: certification-body,
        issue-date: issue-date,
        expiry-date: (+ issue-date validity-period),
        certificate-number: certificate-number,
        verification-status: true,
        last-audit: stacks-block-height,
        audit-score: u0,
        renewal-required: false
      }
    )
    
    ;; Update certified recyclers count if this is their first certification
    (let (
      (recycler-data (unwrap! (map-get? recyclers recycler-id) ERR-RECYCLER-NOT-FOUND))
      (current-certs (get certifications recycler-data))
    )
      (if (is-eq (len current-certs) u0)
        (var-set certified-recyclers (+ (var-get certified-recyclers) u1))
        true
      )
      
      ;; Update recycler's certification list
      (map-set recyclers recycler-id
        (merge recycler-data
          { certifications: (unwrap-panic (as-max-len? (append current-certs cert-type) u10)) }
        )
      )
    )
    
    (ok true)
  )
)

;; Update recycler performance metrics
(define-public (update-performance
  (recycler-id principal)
  (devices-processed uint)
  (weight-processed uint)
  (recovery-rate uint)
  (processing-time uint)
  (compliance-score uint)
  (satisfaction uint)
)
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (recycler-exists recycler-id) ERR-RECYCLER-NOT-FOUND)
    (asserts! (<= recovery-rate u100) ERR-INVALID-PARAMETERS)
    (asserts! (<= compliance-score u100) ERR-INVALID-PARAMETERS)
    (asserts! (<= satisfaction u100) ERR-INVALID-PARAMETERS)
    
    ;; Calculate environmental impact score
    (let (
      (impact-score (calculate-performance-score recovery-rate compliance-score satisfaction))
    )
      (map-set recycler-performance recycler-id
        {
          total-devices-processed: devices-processed,
          total-weight-processed: weight-processed,
          average-recovery-rate: recovery-rate,
          processing-time-avg: processing-time,
          compliance-score: compliance-score,
          customer-satisfaction: satisfaction,
          environmental-impact-score: impact-score,
          last-performance-update: stacks-block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Conduct recycler audit
(define-public (conduct-audit
  (recycler-id principal)
  (audit-type uint)
  (compliance-rating uint)
  (findings (string-ascii 512))
  (corrective-actions (string-ascii 512))
  (follow-up-required bool)
)
  (begin
    (asserts! (is-admin tx-sender) ERR-UNAUTHORIZED)
    (asserts! (recycler-exists recycler-id) ERR-RECYCLER-NOT-FOUND)
    (asserts! (<= compliance-rating MAX-RATING) ERR-INVALID-PARAMETERS)
    
    ;; Record audit
    (map-set audit-records
      { recycler: recycler-id, audit-date: stacks-block-height }
      {
        auditor: tx-sender,
        audit-type: audit-type,
        compliance-rating: compliance-rating,
        findings: findings,
        corrective-actions: corrective-actions,
        follow-up-required: follow-up-required,
        follow-up-date: (if follow-up-required 
                          (+ stacks-block-height u4320) ;; 3 days
                          u0),
        certification-impact: (< compliance-rating u3)
      }
    )
    
    ;; Update recycler status if poor compliance
    (if (< compliance-rating u2)
      (let (
        (recycler-data (unwrap! (map-get? recyclers recycler-id) ERR-RECYCLER-NOT-FOUND))
      )
        (map-set recyclers recycler-id
          (merge recycler-data { status: STATUS-UNDER-REVIEW })
        )
      )
      true
    )
    
    (ok true)
  )
)

;; Update processing capabilities
(define-public (update-capabilities
  (recycler-id principal)
  (smartphones bool)
  (computers bool)
  (tvs bool)
  (appliances bool)
  (batteries bool)
  (hazardous bool)
  (secure-destruction bool)
  (on-site bool)
  (pickup bool)
  (bulk bool)
)
  (begin
    (asserts! (recycler-exists recycler-id) ERR-RECYCLER-NOT-FOUND)
    (asserts! (or (is-admin tx-sender) (is-eq tx-sender recycler-id)) ERR-UNAUTHORIZED)
    
    (map-set processing-capabilities recycler-id
      {
        accepts-smartphones: smartphones,
        accepts-computers: computers,
        accepts-tvs: tvs,
        accepts-appliances: appliances,
        accepts-batteries: batteries,
        accepts-hazardous: hazardous,
        secure-data-destruction: secure-destruction,
        on-site-processing: on-site,
        pickup-service: pickup,
        bulk-processing: bulk
      }
    )
    
    (ok true)
  )
)

;; Grant admin permissions
(define-public (grant-admin-permissions
  (user principal)
  (can-register bool)
  (can-certify bool)
  (can-audit bool)
  (can-suspend bool)
  (admin-level uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set registry-admins user
      {
        can-register: can-register,
        can-certify: can-certify,
        can-audit: can-audit,
        can-suspend: can-suspend,
        admin-level: admin-level
      }
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get recycler information
(define-read-only (get-recycler-info (recycler-id principal))
  (map-get? recyclers recycler-id)
)

;; Get recycler performance
(define-read-only (get-recycler-performance (recycler-id principal))
  (map-get? recycler-performance recycler-id)
)

;; Get certification status
(define-read-only (get-certification (recycler principal) (cert-type uint))
  (map-get? certifications { recycler: recycler, cert-type: cert-type })
)

;; Get processing capabilities
(define-read-only (get-processing-capabilities (recycler-id principal))
  (map-get? processing-capabilities recycler-id)
)

;; Get audit record
(define-read-only (get-audit-record (recycler principal) (audit-date uint))
  (map-get? audit-records { recycler: recycler, audit-date: audit-date })
)

;; Get system statistics
(define-read-only (get-registry-stats)
  {
    total-recyclers: (var-get total-recyclers),
    certified-recyclers: (var-get certified-recyclers),
    certification-rate: (if (> (var-get total-recyclers) u0)
                        (/ (* (var-get certified-recyclers) u100) (var-get total-recyclers))
                        u0),
    system-initialized: (var-get system-initialized)
  }
)

;; Check recycler capacity availability
(define-read-only (get-capacity-status (recycler-id principal))
  (match (map-get? recyclers recycler-id)
    recycler
      (some {
        processing-capacity: (get processing-capacity recycler),
        current-load: (get current-load recycler),
        available-capacity: (if (> (get processing-capacity recycler) (get current-load recycler))
                             (- (get processing-capacity recycler) (get current-load recycler))
                             u0),
        utilization-rate: (if (> (get processing-capacity recycler) u0)
                           (/ (* (get current-load recycler) u100) (get processing-capacity recycler))
                           u0)
      })
    none
  )
)

;; Find recyclers by capability
(define-read-only (find-recyclers-by-capability (capability uint))
  ;; This would require iteration in a real implementation
  ;; For now, return empty list as placeholder
  (list)
)

;; Get recyclers by location
(define-read-only (find-recyclers-by-location (region (string-ascii 64)))
  ;; This would require iteration in a real implementation  
  ;; For now, return empty list as placeholder
  (list)
)

;; Initialize registry system
(define-public (initialize-registry)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (not (var-get system-initialized)) ERR-INVALID-PARAMETERS)
    
    (var-set system-initialized true)
    (var-set next-audit-date (+ stacks-block-height u52560)) ;; ~3 months
    (ok true)
  )
)

