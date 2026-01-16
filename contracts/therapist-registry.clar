;; title: therapist-registry
;; version: 1.0.0
;; summary: Manages therapist registration, credentials, and reputation
;; description: A comprehensive registry for licensed mental health therapists with verification,
;;              specialization tracking, availability management, and reputation scoring

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-registered (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-rating (err u104))
(define-constant err-invalid-rate (err u105))
(define-constant err-not-verified (err u106))
(define-constant err-invalid-specialty (err u107))

;; Data Variables
(define-data-var therapist-count uint u0)
(define-data-var next-therapist-id uint u1)

;; Data Maps
(define-map therapists
  principal
  {
    therapist-id: uint,
    verified: bool,
    license-number: (string-ascii 50),
    specialty: (string-ascii 100),
    methodology: (string-ascii 200),
    hourly-rate: uint,
    available: bool,
    total-sessions: uint,
    max-capacity: uint,
    registered-at: uint,
    last-updated: uint
  }
)

(define-map therapist-reputation
  principal
  {
    total-ratings: uint,
    rating-sum: uint,
    average-rating: uint,
    completed-sessions: uint,
    client-count: uint
  }
)

(define-map therapist-credentials
  principal
  {
    education: (string-ascii 200),
    years-experience: uint,
    certifications: (string-ascii 300),
    languages: (string-ascii 100),
    verified-by: (optional principal),
    verification-date: (optional uint)
  }
)

(define-map therapist-availability
  principal
  {
    monday: bool,
    tuesday: bool,
    wednesday: bool,
    thursday: bool,
    friday: bool,
    saturday: bool,
    sunday: bool,
    sessions-this-week: uint
  }
)

(define-map therapist-by-id
  uint
  principal
)

(define-map session-bookings
  {therapist: principal, session-id: uint}
  {
    client: principal,
    scheduled-time: uint,
    duration: uint,
    status: (string-ascii 20),
    notes-hash: (optional (buff 32))
  }
)

(define-map client-ratings
  {therapist: principal, client: principal}
  {
    rating: uint,
    rated-at: uint,
    comment-hash: (optional (buff 32))
  }
)

;; Public Functions

(define-public (register-therapist 
    (license-number (string-ascii 50))
    (specialty (string-ascii 100))
    (methodology (string-ascii 200))
    (hourly-rate uint)
    (max-capacity uint))
  (let
    (
      (therapist-id (var-get next-therapist-id))
    )
    (asserts! (is-none (map-get? therapists tx-sender)) err-already-registered)
    (asserts! (> hourly-rate u0) err-invalid-rate)
    (asserts! (> (len specialty) u0) err-invalid-specialty)
    
    (map-set therapists tx-sender {
      therapist-id: therapist-id,
      verified: false,
      license-number: license-number,
      specialty: specialty,
      methodology: methodology,
      hourly-rate: hourly-rate,
      available: true,
      total-sessions: u0,
      max-capacity: max-capacity,
      registered-at: stacks-block-height,
      last-updated: stacks-block-height
    })
    
    (map-set therapist-reputation tx-sender {
      total-ratings: u0,
      rating-sum: u0,
      average-rating: u0,
      completed-sessions: u0,
      client-count: u0
    })
    
    (map-set therapist-availability tx-sender {
      monday: true,
      tuesday: true,
      wednesday: true,
      thursday: true,
      friday: true,
      saturday: false,
      sunday: false,
      sessions-this-week: u0
    })
    
    (map-set therapist-by-id therapist-id tx-sender)
    (var-set next-therapist-id (+ therapist-id u1))
    (var-set therapist-count (+ (var-get therapist-count) u1))
    
    (ok therapist-id)
  )
)

(define-public (verify-therapist (therapist principal))
  (let
    (
      (therapist-data (unwrap! (map-get? therapists therapist) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set therapists therapist
      (merge therapist-data {verified: true, last-updated: stacks-block-height})
    )
    
    (map-set therapist-credentials therapist
      (merge
        (default-to
          {education: "", years-experience: u0, certifications: "", languages: "", verified-by: none, verification-date: none}
          (map-get? therapist-credentials therapist)
        )
        {verified-by: (some tx-sender), verification-date: (some stacks-block-height)}
      )
    )
    
    (ok true)
  )
)

(define-public (update-credentials
    (education (string-ascii 200))
    (years-experience uint)
    (certifications (string-ascii 300))
    (languages (string-ascii 100)))
  (begin
    (asserts! (is-some (map-get? therapists tx-sender)) err-not-found)
    
    (map-set therapist-credentials tx-sender {
      education: education,
      years-experience: years-experience,
      certifications: certifications,
      languages: languages,
      verified-by: (get verified-by (default-to
        {education: "", years-experience: u0, certifications: "", languages: "", verified-by: none, verification-date: none}
        (map-get? therapist-credentials tx-sender)
      )),
      verification-date: (get verification-date (default-to
        {education: "", years-experience: u0, certifications: "", languages: "", verified-by: none, verification-date: none}
        (map-get? therapist-credentials tx-sender)
      ))
    })
    
    (ok true)
  )
)

(define-public (update-availability
    (monday bool) (tuesday bool) (wednesday bool) (thursday bool)
    (friday bool) (saturday bool) (sunday bool))
  (let
    (
      (current-availability (unwrap! (map-get? therapist-availability tx-sender) err-not-found))
    )
    (asserts! (is-some (map-get? therapists tx-sender)) err-not-found)
    
    (map-set therapist-availability tx-sender
      (merge current-availability {
        monday: monday,
        tuesday: tuesday,
        wednesday: wednesday,
        thursday: thursday,
        friday: friday,
        saturday: saturday,
        sunday: sunday
      })
    )
    
    (ok true)
  )
)

(define-public (update-hourly-rate (new-rate uint))
  (let
    (
      (therapist-data (unwrap! (map-get? therapists tx-sender) err-not-found))
    )
    (asserts! (> new-rate u0) err-invalid-rate)
    
    (map-set therapists tx-sender
      (merge therapist-data {hourly-rate: new-rate, last-updated: stacks-block-height})
    )
    
    (ok true)
  )
)

(define-public (set-availability-status (available bool))
  (let
    (
      (therapist-data (unwrap! (map-get? therapists tx-sender) err-not-found))
    )
    (map-set therapists tx-sender
      (merge therapist-data {available: available, last-updated: stacks-block-height})
    )
    
    (ok true)
  )
)

(define-public (rate-therapist (therapist principal) (rating uint) (comment-hash (optional (buff 32))))
  (let
    (
      (therapist-data (unwrap! (map-get? therapists therapist) err-not-found))
      (reputation (unwrap! (map-get? therapist-reputation therapist) err-not-found))
      (new-total-ratings (+ (get total-ratings reputation) u1))
      (new-rating-sum (+ (get rating-sum reputation) rating))
      (new-average (/ new-rating-sum new-total-ratings))
    )
    (asserts! (get verified therapist-data) err-not-verified)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    (map-set client-ratings {therapist: therapist, client: tx-sender} {
      rating: rating,
      rated-at: stacks-block-height,
      comment-hash: comment-hash
    })
    
    (map-set therapist-reputation therapist
      (merge reputation {
        total-ratings: new-total-ratings,
        rating-sum: new-rating-sum,
        average-rating: new-average
      })
    )
    
    (ok true)
  )
)

(define-public (record-session-completion (therapist principal))
  (let
    (
      (therapist-data (unwrap! (map-get? therapists therapist) err-not-found))
      (reputation (unwrap! (map-get? therapist-reputation therapist) err-not-found))
    )
    (map-set therapists therapist
      (merge therapist-data {
        total-sessions: (+ (get total-sessions therapist-data) u1),
        last-updated: stacks-block-height
      })
    )
    
    (map-set therapist-reputation therapist
      (merge reputation {
        completed-sessions: (+ (get completed-sessions reputation) u1)
      })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-therapist (therapist principal))
  (ok (map-get? therapists therapist))
)

(define-read-only (get-therapist-by-id (therapist-id uint))
  (match (map-get? therapist-by-id therapist-id)
    therapist-principal (ok (map-get? therapists therapist-principal))
    (ok none)
  )
)

(define-read-only (get-therapist-reputation (therapist principal))
  (ok (map-get? therapist-reputation therapist))
)

(define-read-only (get-therapist-credentials (therapist principal))
  (ok (map-get? therapist-credentials therapist))
)

(define-read-only (get-therapist-availability (therapist principal))
  (ok (map-get? therapist-availability therapist))
)

(define-read-only (get-client-rating (therapist principal) (client principal))
  (ok (map-get? client-ratings {therapist: therapist, client: client}))
)

(define-read-only (is-therapist-verified (therapist principal))
  (match (map-get? therapists therapist)
    therapist-data (ok (get verified therapist-data))
    (ok false)
  )
)

(define-read-only (is-therapist-available (therapist principal))
  (match (map-get? therapists therapist)
    therapist-data (ok (get available therapist-data))
    (ok false)
  )
)

(define-read-only (get-therapist-count)
  (ok (var-get therapist-count))
)

(define-read-only (get-therapist-hourly-rate (therapist principal))
  (match (map-get? therapists therapist)
    therapist-data (ok (some (get hourly-rate therapist-data)))
    (ok none)
  )
)

(define-read-only (get-therapist-capacity (therapist principal))
  (match (map-get? therapists therapist)
    therapist-data (ok {
      total-sessions: (get total-sessions therapist-data),
      max-capacity: (get max-capacity therapist-data),
      available-slots: (if (>= (get total-sessions therapist-data) (get max-capacity therapist-data))
        u0
        (- (get max-capacity therapist-data) (get total-sessions therapist-data))
      )
    })
    err-not-found
  )
)

(define-read-only (get-average-rating (therapist principal))
  (match (map-get? therapist-reputation therapist)
    reputation (ok (some (get average-rating reputation)))
    (ok none)
  )
)

