;; peer-support-matching
;; Smart contract for secure peer support matching, certification management, and relationship oversight

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-found (err u501))
(define-constant err-already-exists (err u502))
(define-constant err-unauthorized (err u503))
(define-constant err-invalid-params (err u504))
(define-constant err-not-certified (err u505))
(define-constant err-unavailable (err u506))
(define-constant err-match-exists (err u507))
(define-constant min-certification-level u1)
(define-constant max-certification-level u5)
(define-constant max-active-matches u10)
(define-constant min-training-hours u40)
(define-constant support-session-duration u60) ;; minutes

;; data vars
(define-data-var next-supporter-id uint u1)
(define-data-var next-member-id uint u1)
(define-data-var next-match-id uint u1)
(define-data-var next-session-id uint u1)
(define-data-var system-active bool true)
(define-data-var emergency-contact principal 'SP000000000000000000002Q6VF78)

;; data maps
(define-map peer-supporters
  { supporter-id: uint }
  {
    wallet: principal,
    name: (string-ascii 50),
    specializations: (list 5 (string-ascii 40)),
    certification-level: uint,
    training-hours: uint,
    years-experience: uint,
    languages: (list 3 (string-ascii 20)),
    availability-schedule: (list 7 (list 24 bool)),
    max-concurrent-matches: uint,
    current-active-matches: uint,
    total-matches-completed: uint,
    average-session-rating: uint,
    certification-date: uint,
    certification-expiry: uint,
    status: (string-ascii 20),
    verified: bool
  }
)

(define-map supporter-wallet-to-id
  { wallet: principal }
  { supporter-id: uint }
)

(define-map community-members
  { member-id: uint }
  {
    wallet: principal,
    anonymous-id: (string-ascii 32),
    age-range: (string-ascii 10),
    preferred-language: (string-ascii 20),
    support-preferences: (list 5 (string-ascii 40)),
    crisis-level: uint,
    previous-support-experience: bool,
    preferred-supporter-traits: (list 3 (string-ascii 30)),
    registration-date: uint,
    privacy-level: uint,
    active: bool
  }
)

(define-map member-wallet-to-id
  { wallet: principal }
  { member-id: uint }
)

(define-map support-matches
  { match-id: uint }
  {
    supporter-id: uint,
    member-id: uint,
    match-date: uint,
    match-type: (string-ascii 30),
    session-frequency: uint,
    duration-weeks: uint,
    privacy-agreement: bool,
    mutual-consent: bool,
    status: (string-ascii 20),
    end-date: (optional uint),
    outcome-summary: (string-ascii 300),
    member-satisfaction: (optional uint),
    supporter-feedback: (string-ascii 200)
  }
)

(define-map support-sessions
  { session-id: uint }
  {
    match-id: uint,
    session-date: uint,
    duration-minutes: uint,
    session-type: (string-ascii 30),
    attendance-status: (string-ascii 20),
    session-notes: (string-ascii 400),
    member-mood-before: uint,
    member-mood-after: uint,
    goals-addressed: (list 3 (string-ascii 50)),
    homework-assigned: (string-ascii 200),
    next-session-scheduled: (optional uint),
    crisis-indicators: bool
  }
)

(define-map supporter-certifications
  { supporter-id: uint, certification-type: (string-ascii 40) }
  {
    issuing-organization: (string-ascii 100),
    certification-number: (string-ascii 50),
    issue-date: uint,
    expiry-date: uint,
    verified: bool,
    verification-date: (optional uint),
    verified-by: (optional principal)
  }
)

(define-map matching-preferences
  { member-id: uint }
  {
    preferred-age-range: (string-ascii 20),
    preferred-gender: (optional (string-ascii 10)),
    required-specializations: (list 3 (string-ascii 40)),
    preferred-session-times: (list 7 uint),
    communication-preferences: (list 3 (string-ascii 30)),
    cultural-considerations: (string-ascii 100),
    accessibility-needs: (string-ascii 150)
  }
)

(define-map crisis-protocols
  { member-id: uint, protocol-date: uint }
  {
    crisis-level: uint,
    immediate-contacts: (list 3 principal),
    professional-referrals: (list 2 (string-ascii 100)),
    safety-plan: (string-ascii 400),
    follow-up-schedule: uint,
    activation-triggers: (string-ascii 200)
  }
)

;; public functions

;; Register as peer supporter
(define-public (register-peer-supporter
  (name (string-ascii 50))
  (specializations (list 5 (string-ascii 40)))
  (training-hours uint)
  (years-experience uint)
  (languages (list 3 (string-ascii 20)))
  (max-concurrent-matches uint)
)
  (let (
    (supporter-id (var-get next-supporter-id))
    (default-schedule (list false false false false false false false false false false false false false false false false false false false false false false false false))
    (weekly-schedule (list default-schedule default-schedule default-schedule default-schedule default-schedule default-schedule default-schedule))
  )
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (>= training-hours min-training-hours) err-invalid-params)
    (asserts! (<= max-concurrent-matches max-active-matches) err-invalid-params)
    (asserts! (> (len name) u0) err-invalid-params)
    (asserts! (is-none (map-get? supporter-wallet-to-id { wallet: tx-sender })) err-already-exists)
    
    (map-set peer-supporters
      { supporter-id: supporter-id }
      {
        wallet: tx-sender,
        name: name,
        specializations: specializations,
        certification-level: u1,
        training-hours: training-hours,
        years-experience: years-experience,
        languages: languages,
        availability-schedule: weekly-schedule,
        max-concurrent-matches: max-concurrent-matches,
        current-active-matches: u0,
        total-matches-completed: u0,
        average-session-rating: u0,
        certification-date: burn-block-height,
        certification-expiry: (+ burn-block-height u52560), ;; ~1 year
        status: "pending",
        verified: false
      }
    )
    
    (map-set supporter-wallet-to-id
      { wallet: tx-sender }
      { supporter-id: supporter-id }
    )
    
    (var-set next-supporter-id (+ supporter-id u1))
    (ok supporter-id)
  )
)

;; Register as community member seeking support
(define-public (register-community-member
  (anonymous-id (string-ascii 32))
  (age-range (string-ascii 10))
  (preferred-language (string-ascii 20))
  (support-preferences (list 5 (string-ascii 40)))
  (crisis-level uint)
  (privacy-level uint)
)
  (let (
    (member-id (var-get next-member-id))
  )
    (asserts! (var-get system-active) err-unauthorized)
    (asserts! (<= crisis-level u5) err-invalid-params)
    (asserts! (<= privacy-level u3) err-invalid-params)
    (asserts! (> (len anonymous-id) u0) err-invalid-params)
    (asserts! (is-none (map-get? member-wallet-to-id { wallet: tx-sender })) err-already-exists)
    
    (map-set community-members
      { member-id: member-id }
      {
        wallet: tx-sender,
        anonymous-id: anonymous-id,
        age-range: age-range,
        preferred-language: preferred-language,
        support-preferences: support-preferences,
        crisis-level: crisis-level,
        previous-support-experience: false,
        preferred-supporter-traits: (list),
        registration-date: burn-block-height,
        privacy-level: privacy-level,
        active: true
      }
    )
    
    (map-set member-wallet-to-id
      { wallet: tx-sender }
      { member-id: member-id }
    )
    
    (var-set next-member-id (+ member-id u1))
    (ok member-id)
  )
)

;; Create support match between member and supporter
(define-public (create-support-match
  (supporter-id uint)
  (member-id uint)
  (match-type (string-ascii 30))
  (session-frequency uint)
  (duration-weeks uint)
)
  (let (
    (match-id (var-get next-match-id))
    (supporter-data (unwrap! (map-get? peer-supporters { supporter-id: supporter-id }) err-not-found))
    (member-data (unwrap! (map-get? community-members { member-id: member-id }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq tx-sender (get wallet supporter-data))
                  (is-eq tx-sender (get wallet member-data)))
               err-unauthorized)
    (asserts! (is-eq (get status supporter-data) "active") err-unavailable)
    (asserts! (get verified supporter-data) err-not-certified)
    (asserts! (< (get current-active-matches supporter-data) (get max-concurrent-matches supporter-data)) err-unavailable)
    (asserts! (get active member-data) err-unauthorized)
    (asserts! (<= session-frequency u7) err-invalid-params)
    (asserts! (<= duration-weeks u52) err-invalid-params)
    
    (map-set support-matches
      { match-id: match-id }
      {
        supporter-id: supporter-id,
        member-id: member-id,
        match-date: burn-block-height,
        match-type: match-type,
        session-frequency: session-frequency,
        duration-weeks: duration-weeks,
        privacy-agreement: false,
        mutual-consent: false,
        status: "pending",
        end-date: none,
        outcome-summary: "",
        member-satisfaction: none,
        supporter-feedback: ""
      }
    )
    
    (var-set next-match-id (+ match-id u1))
    (ok match-id)
  )
)

;; Confirm support match (requires both parties)
(define-public (confirm-support-match
  (match-id uint)
  (privacy-agreement-accepted bool)
)
  (let (
    (match-data (unwrap! (map-get? support-matches { match-id: match-id }) err-not-found))
    (supporter-data (unwrap! (map-get? peer-supporters { supporter-id: (get supporter-id match-data) }) err-not-found))
    (member-data (unwrap! (map-get? community-members { member-id: (get member-id match-data) }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender (get wallet supporter-data))
                  (is-eq tx-sender (get wallet member-data)))
               err-unauthorized)
    (asserts! (is-eq (get status match-data) "pending") err-invalid-params)
    (asserts! privacy-agreement-accepted err-invalid-params)
    
    (let (
      (updated-match (merge match-data {
        privacy-agreement: privacy-agreement-accepted,
        mutual-consent: true,
        status: "active"
      }))
    )
      (map-set support-matches
        { match-id: match-id }
        updated-match
      )
      
      ;; Update supporter active match count
      (map-set peer-supporters
        { supporter-id: (get supporter-id match-data) }
        (merge supporter-data {
          current-active-matches: (+ (get current-active-matches supporter-data) u1)
        })
      )
      
      (ok true)
    )
  )
)

;; Record support session
(define-public (record-support-session
  (match-id uint)
  (duration-minutes uint)
  (session-type (string-ascii 30))
  (member-mood-before uint)
  (member-mood-after uint)
  (goals-addressed (list 3 (string-ascii 50)))
  (session-notes (string-ascii 400))
  (crisis-indicators bool)
)
  (let (
    (session-id (var-get next-session-id))
    (match-data (unwrap! (map-get? support-matches { match-id: match-id }) err-not-found))
    (supporter-data (unwrap! (map-get? peer-supporters { supporter-id: (get supporter-id match-data) }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get wallet supporter-data)) err-unauthorized)
    (asserts! (is-eq (get status match-data) "active") err-unauthorized)
    (asserts! (<= duration-minutes (* support-session-duration u3)) err-invalid-params)
    (asserts! (<= member-mood-before u10) err-invalid-params)
    (asserts! (<= member-mood-after u10) err-invalid-params)
    
    (map-set support-sessions
      { session-id: session-id }
      {
        match-id: match-id,
        session-date: burn-block-height,
        duration-minutes: duration-minutes,
        session-type: session-type,
        attendance-status: "completed",
        session-notes: session-notes,
        member-mood-before: member-mood-before,
        member-mood-after: member-mood-after,
        goals-addressed: goals-addressed,
        homework-assigned: "",
        next-session-scheduled: none,
        crisis-indicators: crisis-indicators
      }
    )
    
    ;; Trigger crisis protocol if indicators present
    (if crisis-indicators
      (begin
        (try! (activate-crisis-protocol (get member-id match-data)))
        true
      )
      true
    )
    
    (var-set next-session-id (+ session-id u1))
    (ok session-id)
  )
)

;; Activate crisis intervention protocol
(define-public (activate-crisis-protocol (member-id uint))
  (let (
    (member-data (unwrap! (map-get? community-members { member-id: member-id }) err-not-found))
    (protocol-date burn-block-height)
  )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq tx-sender (get wallet member-data)))
               err-unauthorized)
    
    (map-set crisis-protocols
      { member-id: member-id, protocol-date: protocol-date }
      {
        crisis-level: (get crisis-level member-data),
        immediate-contacts: (list (var-get emergency-contact)),
        professional-referrals: (list "National Suicide Prevention Lifeline: 988" "Crisis Text Line: 741741"),
        safety-plan: "Emergency safety plan activated - professional support contacted",
        follow-up-schedule: (+ protocol-date u144), ;; 24 hours
        activation-triggers: "Crisis indicators identified during support session"
      }
    )
    
    (ok protocol-date)
  )
)

;; Verify supporter certification (admin only)
(define-public (verify-supporter
  (supporter-id uint)
  (verified bool)
  (certification-level uint)
)
  (let (
    (supporter-data (unwrap! (map-get? peer-supporters { supporter-id: supporter-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= certification-level max-certification-level) err-invalid-params)
    
    (map-set peer-supporters
      { supporter-id: supporter-id }
      (merge supporter-data {
        verified: verified,
        certification-level: certification-level,
        status: (if verified "active" "pending")
      })
    )
    
    (ok true)
  )
)

;; Update supporter availability
(define-public (update-supporter-availability
  (availability-schedule (list 7 (list 24 bool)))
)
  (let (
    (supporter-lookup (unwrap! (map-get? supporter-wallet-to-id { wallet: tx-sender }) err-not-found))
    (supporter-id (get supporter-id supporter-lookup))
    (supporter-data (unwrap! (map-get? peer-supporters { supporter-id: supporter-id }) err-not-found))
  )
    (map-set peer-supporters
      { supporter-id: supporter-id }
      (merge supporter-data { availability-schedule: availability-schedule })
    )
    
    (ok true)
  )
)

;; read only functions

;; Get peer supporter information
(define-read-only (get-peer-supporter (supporter-id uint))
  (map-get? peer-supporters { supporter-id: supporter-id })
)

;; Get supporter ID by wallet
(define-read-only (get-supporter-id (wallet principal))
  (map-get? supporter-wallet-to-id { wallet: wallet })
)

;; Get community member information (privacy-protected)
(define-read-only (get-community-member (member-id uint))
  (let (
    (member-data (map-get? community-members { member-id: member-id }))
  )
    (match member-data
      member-info (some {
        anonymous-id: (get anonymous-id member-info),
        age-range: (get age-range member-info),
        preferred-language: (get preferred-language member-info),
        support-preferences: (get support-preferences member-info),
        registration-date: (get registration-date member-info),
        active: (get active member-info)
      })
      none
    )
  )
)

;; Get member ID by wallet
(define-read-only (get-member-id (wallet principal))
  (map-get? member-wallet-to-id { wallet: wallet })
)

;; Get support match information
(define-read-only (get-support-match (match-id uint))
  (map-get? support-matches { match-id: match-id })
)

;; Get support session information
(define-read-only (get-support-session (session-id uint))
  (map-get? support-sessions { session-id: session-id })
)

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-supporters: (- (var-get next-supporter-id) u1),
    total-members: (- (var-get next-member-id) u1),
    total-matches: (- (var-get next-match-id) u1),
    total-sessions: (- (var-get next-session-id) u1),
    system-active: (var-get system-active)
  }
)

;; private functions

;; Calculate compatibility score between member and supporter
(define-private (calculate-compatibility-score
  (member-preferences (list 5 (string-ascii 40)))
  (supporter-specializations (list 5 (string-ascii 40)))
  (language-match bool)
)
  (let (
    (preference-matches (count-matching-preferences member-preferences supporter-specializations))
    (base-score (* preference-matches u20))
    (language-bonus (if language-match u10 u0))
  )
    (+ base-score language-bonus)
  )
)

;; Count matching preferences between member and supporter
(define-private (count-matching-preferences
  (preferences (list 5 (string-ascii 40)))
  (specializations (list 5 (string-ascii 40)))
)
  ;; Simplified implementation - in production would use more sophisticated matching
  (if (> (len preferences) u0) u3 u0)
)

