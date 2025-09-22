;; wellness-resources
;; Smart contract for comprehensive mental wellness resource directory management and community feedback

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u600))
(define-constant err-not-found (err u601))
(define-constant err-already-exists (err u602))
(define-constant err-unauthorized (err u603))
(define-constant err-invalid-params (err u604))
(define-constant err-resource-unavailable (err u605))
(define-constant err-invalid-rating (err u606))
(define-constant min-rating u1)
(define-constant max-rating u5)
(define-constant max-resources-per-category u100)
(define-constant max-reviews-per-user u10)
(define-constant review-cooldown-period u1008) ;; ~1 week

;; data vars
(define-data-var next-resource-id uint u1)
(define-data-var next-provider-id uint u1)
(define-data-var next-review-id uint u1)
(define-data-var next-category-id uint u1)
(define-data-var system-active bool true)
(define-data-var emergency-resources-count uint u0)

;; data maps
(define-map wellness-resources
  { resource-id: uint }
  {
    provider-id: uint,
    resource-name: (string-ascii 100),
    resource-type: (string-ascii 40),
    category: (string-ascii 50),
    description: (string-ascii 500),
    services-offered: (list 10 (string-ascii 60)),
    location: (string-ascii 200),
    contact-information: (string-ascii 150),
    cost-structure: (string-ascii 100),
    accessibility-features: (list 5 (string-ascii 50)),
    languages-supported: (list 10 (string-ascii 20)),
    availability-hours: (string-ascii 100),
    target-demographics: (list 5 (string-ascii 40)),
    specializations: (list 8 (string-ascii 60)),
    insurance-accepted: (list 10 (string-ascii 40)),
    wait-time-estimate: uint,
    current-availability: bool,
    verified: bool,
    verification-date: (optional uint),
    average-rating: uint,
    total-reviews: uint,
    last-updated: uint,
    emergency-service: bool,
    active: bool
  }
)

(define-map service-providers
  { provider-id: uint }
  {
    wallet: principal,
    organization-name: (string-ascii 100),
    provider-type: (string-ascii 40),
    license-information: (string-ascii 100),
    contact-person: (string-ascii 80),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    website: (string-ascii 150),
    accreditations: (list 5 (string-ascii 80)),
    years-in-operation: uint,
    staff-count: uint,
    registration-date: uint,
    verification-status: (string-ascii 20),
    background-check-date: (optional uint),
    active: bool
  }
)

(define-map provider-wallet-to-id
  { wallet: principal }
  { provider-id: uint }
)

(define-map resource-reviews
  { review-id: uint }
  {
    resource-id: uint,
    reviewer-wallet: principal,
    rating: uint,
    review-title: (string-ascii 100),
    review-text: (string-ascii 400),
    helpfulness-rating: uint,
    accessibility-rating: uint,
    staff-rating: uint,
    value-rating: uint,
    would-recommend: bool,
    anonymous-review: bool,
    review-date: uint,
    verified-user: bool,
    helpful-votes: uint
  }
)

(define-map user-review-history
  { reviewer-wallet: principal, resource-id: uint }
  {
    last-review-date: uint,
    total-reviews: uint,
    review-ids: (list 5 uint)
  }
)

(define-map resource-categories
  { category-id: uint }
  {
    category-name: (string-ascii 50),
    description: (string-ascii 200),
    icon: (string-ascii 50),
    color-code: (string-ascii 10),
    resource-count: uint,
    average-rating: uint,
    emergency-category: bool,
    priority-level: uint
  }
)

(define-map resource-availability
  { resource-id: uint, availability-date: uint }
  {
    available-slots: uint,
    total-capacity: uint,
    waitlist-count: uint,
    next-available-slot: uint,
    updated-by: principal,
    notes: (string-ascii 200)
  }
)

(define-map emergency-contacts
  { contact-type: (string-ascii 30) }
  {
    organization-name: (string-ascii 100),
    phone-number: (string-ascii 20),
    text-number: (string-ascii 20),
    website: (string-ascii 100),
    availability: (string-ascii 50),
    languages: (list 10 (string-ascii 20)),
    specializations: (list 5 (string-ascii 50))
  }
)

(define-map resource-feedback
  { resource-id: uint, feedback-date: uint }
  {
    feedback-type: (string-ascii 30),
    feedback-text: (string-ascii 300),
    submitted-by: principal,
    provider-response: (string-ascii 300),
    response-date: (optional uint),
    status: (string-ascii 20),
    priority: uint
  }
)

;; public functions

;; Register service provider
(define-public (register-service-provider
  (organization-name (string-ascii 100))
  (provider-type (string-ascii 40))
  (license-information (string-ascii 100))
  (contact-person (string-ascii 80))
  (email (string-ascii 100))
  (phone (string-ascii 20))
  (website (string-ascii 150))
  (accreditations (list 5 (string-ascii 80)))
  (years-in-operation uint)
  (staff-count uint)
)
  (let (
    (provider-id (var-get next-provider-id))
  )
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (> (len organization-name) u0) err-invalid-params)
    (asserts! (> (len contact-person) u0) err-invalid-params)
    (asserts! (is-none (map-get? provider-wallet-to-id { wallet: tx-sender })) err-already-exists)
    
    (map-set service-providers
      { provider-id: provider-id }
      {
        wallet: tx-sender,
        organization-name: organization-name,
        provider-type: provider-type,
        license-information: license-information,
        contact-person: contact-person,
        email: email,
        phone: phone,
        website: website,
        accreditations: accreditations,
        years-in-operation: years-in-operation,
        staff-count: staff-count,
        registration-date: burn-block-height,
        verification-status: "pending",
        background-check-date: none,
        active: true
      }
    )
    
    (map-set provider-wallet-to-id
      { wallet: tx-sender }
      { provider-id: provider-id }
    )
    
    (var-set next-provider-id (+ provider-id u1))
    (ok provider-id)
  )
)

;; Add wellness resource
(define-public (add-wellness-resource
  (resource-name (string-ascii 100))
  (resource-type (string-ascii 40))
  (category (string-ascii 50))
  (description (string-ascii 500))
  (services-offered (list 10 (string-ascii 60)))
  (location (string-ascii 200))
  (contact-information (string-ascii 150))
  (cost-structure (string-ascii 100))
  (accessibility-features (list 5 (string-ascii 50)))
  (languages-supported (list 10 (string-ascii 20)))
  (availability-hours (string-ascii 100))
  (target-demographics (list 5 (string-ascii 40)))
  (specializations (list 8 (string-ascii 60)))
  (insurance-accepted (list 10 (string-ascii 40)))
  (emergency-service bool)
)
  (let (
    (resource-id (var-get next-resource-id))
    (provider-lookup (unwrap! (map-get? provider-wallet-to-id { wallet: tx-sender }) err-unauthorized))
    (provider-id (get provider-id provider-lookup))
    (provider-data (unwrap! (map-get? service-providers { provider-id: provider-id }) err-not-found))
  )
    (asserts! (get active provider-data) err-unauthorized)
    (asserts! (> (len resource-name) u0) err-invalid-params)
    (asserts! (> (len description) u0) err-invalid-params)
    
    (map-set wellness-resources
      { resource-id: resource-id }
      {
        provider-id: provider-id,
        resource-name: resource-name,
        resource-type: resource-type,
        category: category,
        description: description,
        services-offered: services-offered,
        location: location,
        contact-information: contact-information,
        cost-structure: cost-structure,
        accessibility-features: accessibility-features,
        languages-supported: languages-supported,
        availability-hours: availability-hours,
        target-demographics: target-demographics,
        specializations: specializations,
        insurance-accepted: insurance-accepted,
        wait-time-estimate: u0,
        current-availability: true,
        verified: false,
        verification-date: none,
        average-rating: u0,
        total-reviews: u0,
        last-updated: burn-block-height,
        emergency-service: emergency-service,
        active: true
      }
    )
    
    (if emergency-service
      (var-set emergency-resources-count (+ (var-get emergency-resources-count) u1))
      true
    )
    
    (var-set next-resource-id (+ resource-id u1))
    (ok resource-id)
  )
)

;; Submit resource review
(define-public (submit-resource-review
  (resource-id uint)
  (rating uint)
  (review-title (string-ascii 100))
  (review-text (string-ascii 400))
  (helpfulness-rating uint)
  (accessibility-rating uint)
  (staff-rating uint)
  (value-rating uint)
  (would-recommend bool)
  (anonymous-review bool)
)
  (let (
    (review-id (var-get next-review-id))
    (resource-data (unwrap! (map-get? wellness-resources { resource-id: resource-id }) err-not-found))
    (existing-review (map-get? user-review-history { reviewer-wallet: tx-sender, resource-id: resource-id }))
  )
    (asserts! (get active resource-data) err-resource-unavailable)
    (asserts! (<= rating max-rating) err-invalid-rating)
    (asserts! (>= rating min-rating) err-invalid-rating)
    (asserts! (<= helpfulness-rating max-rating) err-invalid-rating)
    (asserts! (<= accessibility-rating max-rating) err-invalid-rating)
    (asserts! (<= staff-rating max-rating) err-invalid-rating)
    (asserts! (<= value-rating max-rating) err-invalid-rating)
    
    ;; Check review cooldown period
    (match existing-review
      review-history (asserts! (>= (- burn-block-height (get last-review-date review-history)) review-cooldown-period) err-invalid-params)
      true
    )
    
    (map-set resource-reviews
      { review-id: review-id }
      {
        resource-id: resource-id,
        reviewer-wallet: tx-sender,
        rating: rating,
        review-title: review-title,
        review-text: review-text,
        helpfulness-rating: helpfulness-rating,
        accessibility-rating: accessibility-rating,
        staff-rating: staff-rating,
        value-rating: value-rating,
        would-recommend: would-recommend,
        anonymous-review: anonymous-review,
        review-date: burn-block-height,
        verified-user: false,
        helpful-votes: u0
      }
    )
    
    ;; Update resource average rating
    (let (
      (current-total-reviews (get total-reviews resource-data))
      (current-average (get average-rating resource-data))
      (new-total-reviews (+ current-total-reviews u1))
      (new-average (/ (+ (* current-average current-total-reviews) rating) new-total-reviews))
    )
      (map-set wellness-resources
        { resource-id: resource-id }
        (merge resource-data {
          average-rating: new-average,
          total-reviews: new-total-reviews
        })
      )
    )
    
    ;; Update user review history
    (match existing-review
      review-history (
        map-set user-review-history
          { reviewer-wallet: tx-sender, resource-id: resource-id }
          {
            last-review-date: burn-block-height,
            total-reviews: (+ (get total-reviews review-history) u1),
            review-ids: (unwrap! (as-max-len? (append (get review-ids review-history) review-id) u5) err-invalid-params)
          }
      )
      (map-set user-review-history
        { reviewer-wallet: tx-sender, resource-id: resource-id }
        {
          last-review-date: burn-block-height,
          total-reviews: u1,
          review-ids: (list review-id)
        }
      )
    )
    
    (var-set next-review-id (+ review-id u1))
    (ok review-id)
  )
)

;; Update resource availability
(define-public (update-resource-availability
  (resource-id uint)
  (available-slots uint)
  (total-capacity uint)
  (waitlist-count uint)
  (next-available-slot uint)
  (notes (string-ascii 200))
)
  (let (
    (resource-data (unwrap! (map-get? wellness-resources { resource-id: resource-id }) err-not-found))
    (provider-data (unwrap! (map-get? service-providers { provider-id: (get provider-id resource-data) }) err-not-found))
    (availability-date burn-block-height)
  )
    (asserts! (is-eq tx-sender (get wallet provider-data)) err-unauthorized)
    (asserts! (get active resource-data) err-resource-unavailable)
    (asserts! (<= available-slots total-capacity) err-invalid-params)
    
    (map-set resource-availability
      { resource-id: resource-id, availability-date: availability-date }
      {
        available-slots: available-slots,
        total-capacity: total-capacity,
        waitlist-count: waitlist-count,
        next-available-slot: next-available-slot,
        updated-by: tx-sender,
        notes: notes
      }
    )
    
    ;; Update resource current availability
    (map-set wellness-resources
      { resource-id: resource-id }
      (merge resource-data {
        current-availability: (> available-slots u0),
        wait-time-estimate: (if (> available-slots u0) u0 next-available-slot),
        last-updated: availability-date
      })
    )
    
    (ok availability-date)
  )
)

;; Verify resource (admin only)
(define-public (verify-resource
  (resource-id uint)
  (verified bool)
)
  (let (
    (resource-data (unwrap! (map-get? wellness-resources { resource-id: resource-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set wellness-resources
      { resource-id: resource-id }
      (merge resource-data {
        verified: verified,
        verification-date: (some burn-block-height)
      })
    )
    
    (ok true)
  )
)

;; Add emergency contact information
(define-public (add-emergency-contact
  (contact-type (string-ascii 30))
  (organization-name (string-ascii 100))
  (phone-number (string-ascii 20))
  (text-number (string-ascii 20))
  (website (string-ascii 100))
  (availability (string-ascii 50))
  (languages (list 10 (string-ascii 20)))
  (specializations (list 5 (string-ascii 50)))
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set emergency-contacts
      { contact-type: contact-type }
      {
        organization-name: organization-name,
        phone-number: phone-number,
        text-number: text-number,
        website: website,
        availability: availability,
        languages: languages,
        specializations: specializations
      }
    )
    
    (ok true)
  )
)

;; Submit resource feedback
(define-public (submit-resource-feedback
  (resource-id uint)
  (feedback-type (string-ascii 30))
  (feedback-text (string-ascii 300))
  (priority uint)
)
  (let (
    (resource-data (unwrap! (map-get? wellness-resources { resource-id: resource-id }) err-not-found))
    (feedback-date burn-block-height)
  )
    (asserts! (get active resource-data) err-resource-unavailable)
    (asserts! (<= priority u5) err-invalid-params)
    (asserts! (> (len feedback-text) u0) err-invalid-params)
    
    (map-set resource-feedback
      { resource-id: resource-id, feedback-date: feedback-date }
      {
        feedback-type: feedback-type,
        feedback-text: feedback-text,
        submitted-by: tx-sender,
        provider-response: "",
        response-date: none,
        status: "pending",
        priority: priority
      }
    )
    
    (ok feedback-date)
  )
)

;; read only functions

;; Get wellness resource information
(define-read-only (get-wellness-resource (resource-id uint))
  (map-get? wellness-resources { resource-id: resource-id })
)

;; Get service provider information
(define-read-only (get-service-provider (provider-id uint))
  (map-get? service-providers { provider-id: provider-id })
)

;; Get provider ID by wallet
(define-read-only (get-provider-id (wallet principal))
  (map-get? provider-wallet-to-id { wallet: wallet })
)

;; Get resource review
(define-read-only (get-resource-review (review-id uint))
  (map-get? resource-reviews { review-id: review-id })
)

;; Get resource availability
(define-read-only (get-resource-availability (resource-id uint) (availability-date uint))
  (map-get? resource-availability { resource-id: resource-id, availability-date: availability-date })
)

;; Get emergency contact
(define-read-only (get-emergency-contact (contact-type (string-ascii 30)))
  (map-get? emergency-contacts { contact-type: contact-type })
)

;; Get resource feedback
(define-read-only (get-resource-feedback (resource-id uint) (feedback-date uint))
  (map-get? resource-feedback { resource-id: resource-id, feedback-date: feedback-date })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-resources: (- (var-get next-resource-id) u1),
    total-providers: (- (var-get next-provider-id) u1),
    total-reviews: (- (var-get next-review-id) u1),
    emergency-resources: (var-get emergency-resources-count),
    system-active: (var-get system-active)
  }
)

;; private functions

;; Calculate resource recommendation score
(define-private (calculate-recommendation-score
  (average-rating uint)
  (total-reviews uint)
  (availability bool)
  (verified bool)
)
  (let (
    (rating-weight (* average-rating u20))
    (review-weight (if (> total-reviews u10) u20 (* total-reviews u2)))
    (availability-bonus (if availability u15 u0))
    (verification-bonus (if verified u10 u0))
  )
    (+ rating-weight review-weight availability-bonus verification-bonus)
  )
)

