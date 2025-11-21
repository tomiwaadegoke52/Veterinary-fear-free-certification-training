;; title: fear-free-trainer
;; version: 1.0.0
;; summary: Train handling techniques, implement low-stress protocols, certify staff, assess practice environment, and improve animal welfare
;; description: This contract manages fear-free certification training for veterinary staff,
;; tracking training progress, issuing certifications, and assessing practice environments.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_LEVEL (err u103))
(define-constant ERR_INVALID_STATUS (err u104))
(define-constant ERR_CERT_EXPIRED (err u105))
(define-constant ERR_PREREQUISITES_NOT_MET (err u106))
(define-constant ERR_INVALID_SCORE (err u107))
(define-constant ERR_PRACTICE_NOT_CERTIFIED (err u108))

;; Certification Levels
(define-constant LEVEL_BASIC u1)
(define-constant LEVEL_ADVANCED u2)
(define-constant LEVEL_MASTER u3)

;; Training Status
(define-constant STATUS_ENROLLED u0)
(define-constant STATUS_IN_PROGRESS u1)
(define-constant STATUS_COMPLETED u2)
(define-constant STATUS_FAILED u3)

;; Certification Status
(define-constant CERT_ACTIVE u1)
(define-constant CERT_EXPIRED u2)
(define-constant CERT_REVOKED u3)

;; Assessment Scores
(define-constant SCORE_EXCELLENT u5)
(define-constant SCORE_GOOD u4)
(define-constant SCORE_SATISFACTORY u3)
(define-constant SCORE_NEEDS_IMPROVEMENT u2)
(define-constant SCORE_UNSATISFACTORY u1)

;; Certification validity period (blocks)
(define-constant CERT_VALIDITY_PERIOD u52560) ;; Approximately 1 year

;; Data Variables
(define-data-var staff-nonce uint u0)
(define-data-var training-nonce uint u0)
(define-data-var certification-nonce uint u0)
(define-data-var assessment-nonce uint u0)
(define-data-var practice-nonce uint u0)
(define-data-var total-certifications-issued uint u0)
(define-data-var contract-active bool true)

;; Data Maps

;; Staff member records
(define-map staff-members
  principal
  {
    staff-id: uint,
    name: (string-ascii 64),
    practice-id: uint,
    current-level: uint,
    total-trainings-completed: uint,
    registration-date: uint,
    active: bool
  }
)

;; Training courses
(define-map training-courses
  uint
  {
    course-name: (string-ascii 128),
    level: uint,
    duration-blocks: uint,
    required-score: uint,
    prerequisites: (list 5 uint),
    active: bool,
    created-by: principal,
    created-at: uint
  }
)

;; Training enrollments
(define-map training-enrollments
  {staff: principal, training-id: uint}
  {
    enrollment-id: uint,
    status: uint,
    start-date: uint,
    completion-date: (optional uint),
    practical-score: uint,
    theory-score: uint,
    final-score: uint,
    instructor: (optional principal),
    notes: (string-ascii 256)
  }
)

;; Certifications
(define-map certifications
  uint
  {
    staff: principal,
    level: uint,
    issue-date: uint,
    expiry-date: uint,
    status: uint,
    issuing-authority: principal,
    renewal-count: uint
  }
)

;; Practice assessments
(define-map practice-assessments
  uint
  {
    practice-id: uint,
    assessment-date: uint,
    environment-score: uint,
    equipment-score: uint,
    protocol-score: uint,
    staff-compliance-score: uint,
    overall-score: uint,
    assessor: principal,
    recommendations: (string-ascii 512),
    next-assessment-due: uint
  }
)

;; Veterinary practice records
(define-map veterinary-practices
  uint
  {
    practice-name: (string-ascii 128),
    owner: principal,
    certification-level: uint,
    total-staff: uint,
    certified-staff: uint,
    last-assessment-date: uint,
    registration-date: uint,
    active: bool
  }
)

;; Staff certification lookup
(define-map staff-certifications
  principal
  (list 10 uint) ;; List of certification IDs
)

;; Instructors
(define-map instructors principal bool)
(define-map administrators principal bool)

;; Initialize contract owner
(map-set administrators CONTRACT_OWNER true)
(map-set instructors CONTRACT_OWNER true)

;; Private Functions

(define-private (is-administrator (user principal))
  (default-to false (map-get? administrators user))
)

(define-private (is-instructor (user principal))
  (default-to false (map-get? instructors user))
)

(define-private (increment-staff-nonce)
  (let ((current-nonce (var-get staff-nonce)))
    (var-set staff-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-training-nonce)
  (let ((current-nonce (var-get training-nonce)))
    (var-set training-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-certification-nonce)
  (let ((current-nonce (var-get certification-nonce)))
    (var-set certification-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-assessment-nonce)
  (let ((current-nonce (var-get assessment-nonce)))
    (var-set assessment-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (increment-practice-nonce)
  (let ((current-nonce (var-get practice-nonce)))
    (var-set practice-nonce (+ current-nonce u1))
    current-nonce
  )
)

(define-private (calculate-final-score (practical uint) (theory uint))
  (/ (+ (* practical u60) (* theory u40)) u100)
)

(define-private (is-certification-valid (cert-id uint))
  (match (map-get? certifications cert-id)
    cert (and 
      (is-eq (get status cert) CERT_ACTIVE)
      (> (get expiry-date cert) block-height)
    )
    false
  )
)

;; Public Functions

;; Administrative Functions

(define-public (add-administrator (new-admin principal))
  (begin
    (asserts! (is-administrator tx-sender) ERR_UNAUTHORIZED)
    (ok (map-set administrators new-admin true))
  )
)

(define-public (add-instructor (new-instructor principal))
  (begin
    (asserts! (is-administrator tx-sender) ERR_UNAUTHORIZED)
    (ok (map-set instructors new-instructor true))
  )
)

(define-public (remove-instructor (instructor principal))
  (begin
    (asserts! (is-administrator tx-sender) ERR_UNAUTHORIZED)
    (ok (map-delete instructors instructor))
  )
)

(define-public (toggle-contract-status)
  (begin
    (asserts! (is-administrator tx-sender) ERR_UNAUTHORIZED)
    (ok (var-set contract-active (not (var-get contract-active))))
  )
)

;; Practice Management

(define-public (register-practice (practice-name (string-ascii 128)))
  (let (
    (practice-id (increment-practice-nonce))
  )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (ok (map-set veterinary-practices practice-id {
      practice-name: practice-name,
      owner: tx-sender,
      certification-level: u0,
      total-staff: u0,
      certified-staff: u0,
      last-assessment-date: u0,
      registration-date: block-height,
      active: true
    }))
  )
)

;; Staff Management

(define-public (register-staff
  (name (string-ascii 64))
  (practice-id uint)
)
  (let (
    (staff-id (increment-staff-nonce))
  )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? staff-members tx-sender)) ERR_ALREADY_EXISTS)
    (asserts! (is-some (map-get? veterinary-practices practice-id)) ERR_NOT_FOUND)
    
    (map-set staff-members tx-sender {
      staff-id: staff-id,
      name: name,
      practice-id: practice-id,
      current-level: u0,
      total-trainings-completed: u0,
      registration-date: block-height,
      active: true
    })
    
    ;; Update practice staff count
    (match (map-get? veterinary-practices practice-id)
      practice (map-set veterinary-practices practice-id
        (merge practice {
          total-staff: (+ (get total-staff practice) u1)
        })
      )
      true
    )
    
    (ok staff-id)
  )
)

;; Training Course Management

(define-public (create-training-course
  (course-name (string-ascii 128))
  (level uint)
  (duration-blocks uint)
  (required-score uint)
  (prerequisites (list 5 uint))
)
  (let (
    (training-id (increment-training-nonce))
  )
    (asserts! (is-administrator tx-sender) ERR_UNAUTHORIZED)
    (asserts! (<= level LEVEL_MASTER) ERR_INVALID_LEVEL)
    (asserts! (<= required-score u100) ERR_INVALID_SCORE)
    
    (ok (map-set training-courses training-id {
      course-name: course-name,
      level: level,
      duration-blocks: duration-blocks,
      required-score: required-score,
      prerequisites: prerequisites,
      active: true,
      created-by: tx-sender,
      created-at: block-height
    }))
  )
)

;; Training Enrollment

(define-public (enroll-in-training (training-id uint))
  (let (
    (staff (unwrap! (map-get? staff-members tx-sender) ERR_NOT_FOUND))
    (training (unwrap! (map-get? training-courses training-id) ERR_NOT_FOUND))
    (enrollment-id (increment-training-nonce))
  )
    (asserts! (var-get contract-active) ERR_UNAUTHORIZED)
    (asserts! (get active training) ERR_NOT_FOUND)
    (asserts! (is-none (map-get? training-enrollments {staff: tx-sender, training-id: training-id})) ERR_ALREADY_EXISTS)
    
    (ok (map-set training-enrollments {staff: tx-sender, training-id: training-id} {
      enrollment-id: enrollment-id,
      status: STATUS_ENROLLED,
      start-date: block-height,
      completion-date: none,
      practical-score: u0,
      theory-score: u0,
      final-score: u0,
      instructor: none,
      notes: ""
    }))
  )
)

;; Complete Training Assessment

(define-public (complete-training-assessment
  (staff-member principal)
  (training-id uint)
  (practical-score uint)
  (theory-score uint)
  (notes (string-ascii 256))
)
  (let (
    (enrollment (unwrap! (map-get? training-enrollments {staff: staff-member, training-id: training-id}) ERR_NOT_FOUND))
    (training (unwrap! (map-get? training-courses training-id) ERR_NOT_FOUND))
    (final-score (calculate-final-score practical-score theory-score))
    (passed (>= final-score (get required-score training)))
  )
    (asserts! (is-instructor tx-sender) ERR_UNAUTHORIZED)
    (asserts! (<= practical-score u100) ERR_INVALID_SCORE)
    (asserts! (<= theory-score u100) ERR_INVALID_SCORE)
    
    (map-set training-enrollments {staff: staff-member, training-id: training-id}
      (merge enrollment {
        status: (if passed STATUS_COMPLETED STATUS_FAILED),
        completion-date: (some block-height),
        practical-score: practical-score,
        theory-score: theory-score,
        final-score: final-score,
        instructor: (some tx-sender),
        notes: notes
      })
    )
    
    ;; Update staff record if passed
    (if passed
      (match (map-get? staff-members staff-member)
        staff-record (map-set staff-members staff-member
          (merge staff-record {
            total-trainings-completed: (+ (get total-trainings-completed staff-record) u1),
            current-level: (get level training)
          })
        )
        false
      )
      true
    )
    
    (ok passed)
  )
)

;; Issue Certification

(define-public (issue-certification
  (staff-member principal)
  (level uint)
)
  (let (
    (cert-id (increment-certification-nonce))
    (staff (unwrap! (map-get? staff-members staff-member) ERR_NOT_FOUND))
  )
    (asserts! (is-administrator tx-sender) ERR_UNAUTHORIZED)
    (asserts! (<= level LEVEL_MASTER) ERR_INVALID_LEVEL)
    
    (map-set certifications cert-id {
      staff: staff-member,
      level: level,
      issue-date: block-height,
      expiry-date: (+ block-height CERT_VALIDITY_PERIOD),
      status: CERT_ACTIVE,
      issuing-authority: tx-sender,
      renewal-count: u0
    })
    
    ;; Add to staff certifications list
    (let (
      (current-certs (default-to (list) (map-get? staff-certifications staff-member)))
    )
      (map-set staff-certifications staff-member (unwrap-panic (as-max-len? (append current-certs cert-id) u10)))
    )
    
    ;; Update practice certified staff count
    (match (map-get? veterinary-practices (get practice-id staff))
      practice (map-set veterinary-practices (get practice-id staff)
        (merge practice {
          certified-staff: (+ (get certified-staff practice) u1)
        })
      )
      true
    )
    
    (var-set total-certifications-issued (+ (var-get total-certifications-issued) u1))
    (ok cert-id)
  )
)

;; Renew Certification

(define-public (renew-certification (cert-id uint))
  (let (
    (cert (unwrap! (map-get? certifications cert-id) ERR_NOT_FOUND))
  )
    (asserts! (is-eq (get staff cert) tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status cert) CERT_ACTIVE) ERR_INVALID_STATUS)
    
    (ok (map-set certifications cert-id
      (merge cert {
        expiry-date: (+ block-height CERT_VALIDITY_PERIOD),
        renewal-count: (+ (get renewal-count cert) u1)
      })
    ))
  )
)

;; Revoke Certification

(define-public (revoke-certification (cert-id uint))
  (let (
    (cert (unwrap! (map-get? certifications cert-id) ERR_NOT_FOUND))
  )
    (asserts! (is-administrator tx-sender) ERR_UNAUTHORIZED)
    
    (ok (map-set certifications cert-id
      (merge cert {
        status: CERT_REVOKED
      })
    ))
  )
)

;; Practice Assessment

(define-public (conduct-practice-assessment
  (practice-id uint)
  (environment-score uint)
  (equipment-score uint)
  (protocol-score uint)
  (staff-compliance-score uint)
  (recommendations (string-ascii 512))
)
  (let (
    (assessment-id (increment-assessment-nonce))
    (practice (unwrap! (map-get? veterinary-practices practice-id) ERR_NOT_FOUND))
    (overall-score (/ (+ environment-score equipment-score protocol-score staff-compliance-score) u4))
  )
    (asserts! (is-instructor tx-sender) ERR_UNAUTHORIZED)
    (asserts! (<= environment-score SCORE_EXCELLENT) ERR_INVALID_SCORE)
    (asserts! (<= equipment-score SCORE_EXCELLENT) ERR_INVALID_SCORE)
    (asserts! (<= protocol-score SCORE_EXCELLENT) ERR_INVALID_SCORE)
    (asserts! (<= staff-compliance-score SCORE_EXCELLENT) ERR_INVALID_SCORE)
    
    (map-set practice-assessments assessment-id {
      practice-id: practice-id,
      assessment-date: block-height,
      environment-score: environment-score,
      equipment-score: equipment-score,
      protocol-score: protocol-score,
      staff-compliance-score: staff-compliance-score,
      overall-score: overall-score,
      assessor: tx-sender,
      recommendations: recommendations,
      next-assessment-due: (+ block-height CERT_VALIDITY_PERIOD)
    })
    
    ;; Update practice record
    (map-set veterinary-practices practice-id
      (merge practice {
        last-assessment-date: block-height,
        certification-level: overall-score
      })
    )
    
    (ok assessment-id)
  )
)

;; Read-Only Functions

(define-read-only (get-staff-member (staff principal))
  (ok (map-get? staff-members staff))
)

(define-read-only (get-training-course (training-id uint))
  (ok (map-get? training-courses training-id))
)

(define-read-only (get-training-enrollment (staff principal) (training-id uint))
  (ok (map-get? training-enrollments {staff: staff, training-id: training-id}))
)

(define-read-only (get-certification (cert-id uint))
  (ok (map-get? certifications cert-id))
)

(define-read-only (get-staff-certifications (staff principal))
  (ok (map-get? staff-certifications staff))
)

(define-read-only (get-practice (practice-id uint))
  (ok (map-get? veterinary-practices practice-id))
)

(define-read-only (get-practice-assessment (assessment-id uint))
  (ok (map-get? practice-assessments assessment-id))
)

(define-read-only (is-admin (user principal))
  (ok (is-administrator user))
)

(define-read-only (is-instructor-active (user principal))
  (ok (is-instructor user))
)

(define-read-only (check-certification-status (cert-id uint))
  (ok (is-certification-valid cert-id))
)

(define-read-only (get-contract-stats)
  (ok {
    total-certifications: (var-get total-certifications-issued),
    contract-active: (var-get contract-active),
    total-staff: (var-get staff-nonce),
    total-practices: (var-get practice-nonce),
    total-trainings: (var-get training-nonce)
  })
)

(define-read-only (get-contract-owner)
  (ok CONTRACT_OWNER)
)

