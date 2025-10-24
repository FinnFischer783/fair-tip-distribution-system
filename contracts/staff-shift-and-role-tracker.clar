;; Staff Shift and Role Tracker Contract
;; Records detailed shift information, roles, performance metrics, and tip pool eligibility

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))

;; Role definitions with point values
(define-constant role-server u100)
(define-constant role-bartender u110)
(define-constant role-host u80)
(define-constant role-busser u70)
(define-constant role-barback u70)
(define-constant role-manager u120)

;; Data Variables
(define-data-var next-shift-id uint u1)
(define-data-var next-staff-id uint u1)
(define-data-var next-feedback-id uint u1)

;; Data Maps
;; Staff member information
(define-map staff-members
  { staff-id: uint }
  {
    wallet: principal,
    name: (string-ascii 50),
    role: uint,
    seniority-level: uint,
    total-shifts: uint,
    active: bool,
    created-at: uint
  }
)

;; Shift records
(define-map shifts
  { shift-id: uint }
  {
    staff-id: uint,
    start-time: uint,
    end-time: uint,
    role: uint,
    hours-worked: uint,
    customer-interactions: uint,
    special-duties: (string-ascii 200),
    performance-score: uint,
    eligible-for-tips: bool,
    recorded-by: principal
  }
)

;; Customer feedback
(define-map customer-feedback
  { feedback-id: uint }
  {
    staff-id: uint,
    shift-id: uint,
    rating: uint,
    comments: (string-ascii 300),
    submitted-at: uint
  }
)

;; Peer recognition
(define-map peer-recognition
  { staff-id: uint, period: uint }
  {
    recognition-count: uint,
    teamwork-score: uint,
    last-updated: uint
  }
)

;; Staff wallet to ID mapping
(define-map wallet-to-staff
  { wallet: principal }
  { staff-id: uint }
)

;; Manager authorization
(define-map authorized-managers
  { manager: principal }
  { authorized: bool }
)

;; Read-only functions
(define-read-only (get-staff-member (staff-id uint))
  (map-get? staff-members { staff-id: staff-id })
)

(define-read-only (get-shift (shift-id uint))
  (map-get? shifts { shift-id: shift-id })
)

(define-read-only (get-staff-by-wallet (wallet principal))
  (match (map-get? wallet-to-staff { wallet: wallet })
    entry (map-get? staff-members { staff-id: (get staff-id entry) })
    none
  )
)

(define-read-only (get-feedback (feedback-id uint))
  (map-get? customer-feedback { feedback-id: feedback-id })
)

(define-read-only (get-peer-recognition (staff-id uint) (period uint))
  (map-get? peer-recognition { staff-id: staff-id, period: period })
)

(define-read-only (is-manager (manager principal))
  (default-to false (get authorized (map-get? authorized-managers { manager: manager })))
)

(define-read-only (calculate-tip-eligibility-score (staff-id uint))
  (let
    (
      (staff (unwrap! (get-staff-member staff-id) (err err-not-found)))
    )
    (ok (* (get seniority-level staff) (get total-shifts staff)))
  )
)

;; Private helper functions
(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-authorized)
  (or (is-owner) (is-manager tx-sender))
)

;; Public functions
(define-public (add-manager (manager principal))
  (begin
    (asserts! (is-owner) err-owner-only)
    (ok (map-set authorized-managers { manager: manager } { authorized: true }))
  )
)

(define-public (remove-manager (manager principal))
  (begin
    (asserts! (is-owner) err-owner-only)
    (ok (map-delete authorized-managers { manager: manager }))
  )
)

(define-public (register-staff (wallet principal) (name (string-ascii 50)) (role uint))
  (let
    (
      (staff-id (var-get next-staff-id))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (is-none (map-get? wallet-to-staff { wallet: wallet })) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-input)
    
    (map-set staff-members
      { staff-id: staff-id }
      {
        wallet: wallet,
        name: name,
        role: role,
        seniority-level: u1,
        total-shifts: u0,
        active: true,
        created-at: burn-block-height
      }
    )
    
    (map-set wallet-to-staff { wallet: wallet } { staff-id: staff-id })
    (var-set next-staff-id (+ staff-id u1))
    (ok staff-id)
  )
)

(define-public (update-staff-status (staff-id uint) (active bool))
  (let
    (
      (staff (unwrap! (get-staff-member staff-id) err-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    (ok (map-set staff-members
      { staff-id: staff-id }
      (merge staff { active: active })
    ))
  )
)

(define-public (record-shift 
  (staff-id uint)
  (start-time uint)
  (end-time uint)
  (role uint)
  (customer-interactions uint)
  (special-duties (string-ascii 200))
  (performance-score uint)
)
  (let
    (
      (shift-id (var-get next-shift-id))
      (staff (unwrap! (get-staff-member staff-id) err-not-found))
      (hours-worked (/ (- end-time start-time) u3600))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (get active staff) err-invalid-input)
    (asserts! (> end-time start-time) err-invalid-input)
    (asserts! (<= performance-score u100) err-invalid-input)
    
    (map-set shifts
      { shift-id: shift-id }
      {
        staff-id: staff-id,
        start-time: start-time,
        end-time: end-time,
        role: role,
        hours-worked: hours-worked,
        customer-interactions: customer-interactions,
        special-duties: special-duties,
        performance-score: performance-score,
        eligible-for-tips: (>= hours-worked u2),
        recorded-by: tx-sender
      }
    )
    
    (map-set staff-members
      { staff-id: staff-id }
      (merge staff { total-shifts: (+ (get total-shifts staff) u1) })
    )
    
    (var-set next-shift-id (+ shift-id u1))
    (ok shift-id)
  )
)

(define-public (submit-customer-feedback
  (staff-id uint)
  (shift-id uint)
  (rating uint)
  (comments (string-ascii 300))
)
  (let
    (
      (feedback-id (var-get next-feedback-id))
    )
    (asserts! (<= rating u5) err-invalid-input)
    (unwrap! (get-staff-member staff-id) err-not-found)
    (unwrap! (get-shift shift-id) err-not-found)
    
    (map-set customer-feedback
      { feedback-id: feedback-id }
      {
        staff-id: staff-id,
        shift-id: shift-id,
        rating: rating,
        comments: comments,
        submitted-at: burn-block-height
      }
    )
    
    (var-set next-feedback-id (+ feedback-id u1))
    (ok feedback-id)
  )
)

(define-public (update-peer-recognition
  (staff-id uint)
  (period uint)
  (recognition-count uint)
  (teamwork-score uint)
)
  (begin
    (asserts! (is-authorized) err-unauthorized)
    (unwrap! (get-staff-member staff-id) err-not-found)
    (asserts! (<= teamwork-score u100) err-invalid-input)
    
    (ok (map-set peer-recognition
      { staff-id: staff-id, period: period }
      {
        recognition-count: recognition-count,
        teamwork-score: teamwork-score,
        last-updated: burn-block-height
      }
    ))
  )
)

(define-public (update-seniority (staff-id uint) (new-level uint))
  (let
    (
      (staff (unwrap! (get-staff-member staff-id) err-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (> new-level u0) err-invalid-input)
    (ok (map-set staff-members
      { staff-id: staff-id }
      (merge staff { seniority-level: new-level })
    ))
  )
)

;; Initialize contract owner as first manager
(map-set authorized-managers { manager: contract-owner } { authorized: true })

;; title: staff-shift-and-role-tracker
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

