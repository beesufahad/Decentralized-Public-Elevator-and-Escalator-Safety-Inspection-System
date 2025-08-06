;; Emergency Elevator Rescue Coordination Contract
;; Manages emergency response when people are trapped in elevators

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-INVALID-INPUT (err u401))
(define-constant ERR-NOT-FOUND (err u402))
(define-constant ERR-ALREADY-EXISTS (err u403))
(define-constant ERR-EMERGENCY-ACTIVE (err u404))

;; Data Variables
(define-data-var next-emergency-id uint u1)
(define-data-var next-responder-id uint u1)
(define-data-var next-team-id uint u1)

;; Data Maps
(define-map emergency-incidents
  { emergency-id: uint }
  {
    building-id: uint,
    elevator-id: uint,
    reported-by: principal,
    report-time: uint,
    passenger-count: uint,
    severity-level: uint, ;; 1-5 scale
    description: (string-ascii 500),
    status: (string-ascii 20),
    response-time: (optional uint),
    resolution-time: (optional uint),
    rescue-method: (optional (string-ascii 100)),
    created-at: uint
  }
)

(define-map emergency-responders
  { responder-id: uint }
  {
    principal: principal,
    name: (string-ascii 100),
    organization: (string-ascii 100),
    certification-level: uint,
    specializations: (list 10 (string-ascii 50)),
    contact-info: (string-ascii 200),
    availability-status: (string-ascii 20),
    response-rating: uint,
    created-at: uint
  }
)

(define-map rescue-teams
  { team-id: uint }
  {
    team-name: (string-ascii 100),
    lead-responder-id: uint,
    team-members: (list 10 uint),
    coverage-area: (string-ascii 200),
    equipment-level: uint,
    active: bool,
    created-at: uint
  }
)

(define-map emergency-assignments
  { emergency-id: uint, team-id: uint }
  {
    assigned: bool,
    assignment-time: uint,
    arrival-time: (optional uint),
    completion-time: (optional uint)
  }
)

;; Public Functions

;; Report emergency incident
(define-public (report-emergency (building-id uint) (elevator-id uint) (passenger-count uint) (severity-level uint) (description (string-ascii 500)))
  (let ((emergency-id (var-get next-emergency-id)))
    (asserts! (> building-id u0) ERR-INVALID-INPUT)
    (asserts! (> elevator-id u0) ERR-INVALID-INPUT)
    (asserts! (and (>= severity-level u1) (<= severity-level u5)) ERR-INVALID-INPUT)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)

    (map-set emergency-incidents
      { emergency-id: emergency-id }
      {
        building-id: building-id,
        elevator-id: elevator-id,
        reported-by: tx-sender,
        report-time: block-height,
        passenger-count: passenger-count,
        severity-level: severity-level,
        description: description,
        status: "reported",
        response-time: none,
        resolution-time: none,
        rescue-method: none,
        created-at: block-height
      }
    )

    (var-set next-emergency-id (+ emergency-id u1))
    (ok emergency-id)
  )
)

;; Register emergency responder
(define-public (register-responder (responder-principal principal) (name (string-ascii 100)) (organization (string-ascii 100)) (certification-level uint) (specializations (list 10 (string-ascii 50))) (contact-info (string-ascii 200)))
  (let ((responder-id (var-get next-responder-id)))
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len organization) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= certification-level u1) (<= certification-level u5)) ERR-INVALID-INPUT)

    (map-set emergency-responders
      { responder-id: responder-id }
      {
        principal: responder-principal,
        name: name,
        organization: organization,
        certification-level: certification-level,
        specializations: specializations,
        contact-info: contact-info,
        availability-status: "available",
        response-rating: u5,
        created-at: block-height
      }
    )

    (var-set next-responder-id (+ responder-id u1))
    (ok responder-id)
  )
)

;; Create rescue team
(define-public (create-rescue-team (team-name (string-ascii 100)) (lead-responder-id uint) (team-members (list 10 uint)) (coverage-area (string-ascii 200)) (equipment-level uint))
  (let (
    (team-id (var-get next-team-id))
    (lead-responder (unwrap! (map-get? emergency-responders { responder-id: lead-responder-id }) ERR-NOT-FOUND))
  )
    (asserts! (> (len team-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len coverage-area) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= equipment-level u1) (<= equipment-level u5)) ERR-INVALID-INPUT)

    (map-set rescue-teams
      { team-id: team-id }
      {
        team-name: team-name,
        lead-responder-id: lead-responder-id,
        team-members: team-members,
        coverage-area: coverage-area,
        equipment-level: equipment-level,
        active: true,
        created-at: block-height
      }
    )

    (var-set next-team-id (+ team-id u1))
    (ok team-id)
  )
)

;; Assign team to emergency
(define-public (assign-team-to-emergency (emergency-id uint) (team-id uint))
  (let (
    (emergency (unwrap! (map-get? emergency-incidents { emergency-id: emergency-id }) ERR-NOT-FOUND))
    (team (unwrap! (map-get? rescue-teams { team-id: team-id }) ERR-NOT-FOUND))
  )
    (asserts! (is-eq (get status emergency) "reported") ERR-INVALID-INPUT)
    (asserts! (get active team) ERR-NOT-AUTHORIZED)

    (map-set emergency-assignments
      { emergency-id: emergency-id, team-id: team-id }
      {
        assigned: true,
        assignment-time: block-height,
        arrival-time: none,
        completion-time: none
      }
    )

    ;; Update emergency status
    (map-set emergency-incidents
      { emergency-id: emergency-id }
      (merge emergency {
        status: "assigned",
        response-time: (some block-height)
      })
    )

    (ok true)
  )
)

;; Update emergency status
(define-public (update-emergency-status (emergency-id uint) (status (string-ascii 20)) (rescue-method (optional (string-ascii 100))))
  (let ((emergency (unwrap! (map-get? emergency-incidents { emergency-id: emergency-id }) ERR-NOT-FOUND)))
    (asserts! (> (len status) u0) ERR-INVALID-INPUT)

    (map-set emergency-incidents
      { emergency-id: emergency-id }
      (merge emergency {
        status: status,
        rescue-method: rescue-method,
        resolution-time: (if (is-eq status "resolved") (some block-height) (get resolution-time emergency))
      })
    )

    (ok true)
  )
)

;; Update responder availability
(define-public (update-responder-availability (responder-id uint) (availability-status (string-ascii 20)))
  (let ((responder (unwrap! (map-get? emergency-responders { responder-id: responder-id }) ERR-NOT-FOUND)))
    (asserts! (> (len availability-status) u0) ERR-INVALID-INPUT)

    (map-set emergency-responders
      { responder-id: responder-id }
      (merge responder { availability-status: availability-status })
    )

    (ok true)
  )
)

;; Update responder rating
(define-public (update-responder-rating (responder-id uint) (rating uint))
  (let ((responder (unwrap! (map-get? emergency-responders { responder-id: responder-id }) ERR-NOT-FOUND)))
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-INPUT)

    (map-set emergency-responders
      { responder-id: responder-id }
      (merge responder { response-rating: rating })
    )

    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-emergency-incident (emergency-id uint))
  (map-get? emergency-incidents { emergency-id: emergency-id })
)

(define-read-only (get-emergency-responder (responder-id uint))
  (map-get? emergency-responders { responder-id: responder-id })
)

(define-read-only (get-rescue-team (team-id uint))
  (map-get? rescue-teams { team-id: team-id })
)

(define-read-only (get-emergency-assignment (emergency-id uint) (team-id uint))
  (map-get? emergency-assignments { emergency-id: emergency-id, team-id: team-id })
)

(define-read-only (is-emergency-active (emergency-id uint))
  (match (map-get? emergency-incidents { emergency-id: emergency-id })
    emergency (not (is-eq (get status emergency) "resolved"))
    false
  )
)

(define-read-only (get-response-time (emergency-id uint))
  (match (map-get? emergency-incidents { emergency-id: emergency-id })
    emergency (match (get response-time emergency)
      response-time (- response-time (get report-time emergency))
      u0
    )
    u0
  )
)

(define-read-only (is-responder-available (responder-id uint))
  (match (map-get? emergency-responders { responder-id: responder-id })
    responder (is-eq (get availability-status responder) "available")
    false
  )
)
