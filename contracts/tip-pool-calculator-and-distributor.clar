;; Tip Pool Calculator and Distributor Contract
;; Manages tip pool calculations and distributions with configurable formulas

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-already-distributed (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-insufficient-balance (err u205))

;; Distribution formula constants
(define-constant base-rate u100)
(define-constant performance-multiplier u15)
(define-constant seniority-multiplier u10)
(define-constant minimum-hours-for-tips u2)

;; Data Variables
(define-data-var next-pool-id uint u1)
(define-data-var next-distribution-id uint u1)
(define-data-var next-payment-id uint u1)
(define-data-var total-tips-distributed uint u0)

;; Data Maps
;; Tip pool information
(define-map tip-pools
  { pool-id: uint }
  {
    name: (string-ascii 50),
    period-start: uint,
    period-end: uint,
    total-amount: uint,
    distributed-amount: uint,
    status: (string-ascii 20),
    created-by: principal,
    distribution-formula: uint
  }
)

;; Individual tip shares
(define-map tip-shares
  { pool-id: uint, staff-id: uint }
  {
    hours-worked: uint,
    role-points: uint,
    performance-score: uint,
    seniority-level: uint,
    customer-feedback-avg: uint,
    calculated-share: uint,
    actual-amount: uint,
    paid: bool
  }
)

;; Distribution records
(define-map distributions
  { distribution-id: uint }
  {
    pool-id: uint,
    total-participants: uint,
    total-distributed: uint,
    distribution-date: uint,
    processed-by: principal,
    notes: (string-ascii 200)
  }
)

;; Payment records
(define-map payments
  { payment-id: uint }
  {
    staff-id: uint,
    pool-id: uint,
    amount: uint,
    payment-date: uint,
    payment-method: (string-ascii 50),
    processed: bool
  }
)

;; Manager authorization
(define-map authorized-managers
  { manager: principal }
  { authorized: bool }
)

;; Distribution formulas
(define-map formulas
  { formula-id: uint }
  {
    name: (string-ascii 50),
    hours-weight: uint,
    role-weight: uint,
    performance-weight: uint,
    seniority-weight: uint,
    active: bool
  }
)

;; Special adjustments
(define-map special-adjustments
  { pool-id: uint, staff-id: uint }
  {
    adjustment-amount: int,
    reason: (string-ascii 200),
    applied-by: principal
  }
)

;; Read-only functions
(define-read-only (get-tip-pool (pool-id uint))
  (map-get? tip-pools { pool-id: pool-id })
)

(define-read-only (get-tip-share (pool-id uint) (staff-id uint))
  (map-get? tip-shares { pool-id: pool-id, staff-id: staff-id })
)

(define-read-only (get-distribution (distribution-id uint))
  (map-get? distributions { distribution-id: distribution-id })
)

(define-read-only (get-payment (payment-id uint))
  (map-get? payments { payment-id: payment-id })
)

(define-read-only (get-formula (formula-id uint))
  (map-get? formulas { formula-id: formula-id })
)

(define-read-only (get-special-adjustment (pool-id uint) (staff-id uint))
  (map-get? special-adjustments { pool-id: pool-id, staff-id: staff-id })
)

(define-read-only (is-manager (manager principal))
  (default-to false (get authorized (map-get? authorized-managers { manager: manager })))
)

(define-read-only (get-total-tips-distributed)
  (ok (var-get total-tips-distributed))
)

(define-read-only (calculate-staff-share
  (hours-worked uint)
  (role-points uint)
  (performance-score uint)
  (seniority-level uint)
  (formula-id uint)
)
  (let
    (
      (formula (unwrap! (get-formula formula-id) (err err-not-found)))
      (hours-component (* hours-worked (get hours-weight formula)))
      (role-component (* role-points (get role-weight formula)))
      (performance-component (* performance-score (get performance-weight formula)))
      (seniority-component (* seniority-level (get seniority-weight formula)))
      (total-points (+ (+ hours-component role-component) (+ performance-component seniority-component)))
    )
    (ok total-points)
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

(define-public (create-formula
  (formula-id uint)
  (name (string-ascii 50))
  (hours-weight uint)
  (role-weight uint)
  (performance-weight uint)
  (seniority-weight uint)
)
  (begin
    (asserts! (is-authorized) err-unauthorized)
    (ok (map-set formulas
      { formula-id: formula-id }
      {
        name: name,
        hours-weight: hours-weight,
        role-weight: role-weight,
        performance-weight: performance-weight,
        seniority-weight: seniority-weight,
        active: true
      }
    ))
  )
)

(define-public (create-tip-pool
  (name (string-ascii 50))
  (period-start uint)
  (period-end uint)
  (total-amount uint)
  (formula-id uint)
)
  (let
    (
      (pool-id (var-get next-pool-id))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (> period-end period-start) err-invalid-input)
    (asserts! (> total-amount u0) err-invalid-input)
    
    (map-set tip-pools
      { pool-id: pool-id }
      {
        name: name,
        period-start: period-start,
        period-end: period-end,
        total-amount: total-amount,
        distributed-amount: u0,
        status: "open",
        created-by: tx-sender,
        distribution-formula: formula-id
      }
    )
    
    (var-set next-pool-id (+ pool-id u1))
    (ok pool-id)
  )
)

(define-public (add-staff-to-pool
  (pool-id uint)
  (staff-id uint)
  (hours-worked uint)
  (role-points uint)
  (performance-score uint)
  (seniority-level uint)
  (feedback-avg uint)
)
  (let
    (
      (pool (unwrap! (get-tip-pool pool-id) err-not-found))
      (formula-id (get distribution-formula pool))
      (calculated-points (unwrap! (calculate-staff-share hours-worked role-points performance-score seniority-level formula-id) err-invalid-input))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (>= hours-worked minimum-hours-for-tips) err-invalid-input)
    (asserts! (<= performance-score u100) err-invalid-input)
    (asserts! (<= feedback-avg u5) err-invalid-input)
    
    (ok (map-set tip-shares
      { pool-id: pool-id, staff-id: staff-id }
      {
        hours-worked: hours-worked,
        role-points: role-points,
        performance-score: performance-score,
        seniority-level: seniority-level,
        customer-feedback-avg: feedback-avg,
        calculated-share: calculated-points,
        actual-amount: u0,
        paid: false
      }
    ))
  )
)

(define-public (apply-special-adjustment
  (pool-id uint)
  (staff-id uint)
  (adjustment-amount int)
  (reason (string-ascii 200))
)
  (begin
    (asserts! (is-authorized) err-unauthorized)
    (unwrap! (get-tip-pool pool-id) err-not-found)
    
    (ok (map-set special-adjustments
      { pool-id: pool-id, staff-id: staff-id }
      {
        adjustment-amount: adjustment-amount,
        reason: reason,
        applied-by: tx-sender
      }
    ))
  )
)

(define-public (finalize-distribution
  (pool-id uint)
  (staff-id uint)
  (final-amount uint)
)
  (let
    (
      (pool (unwrap! (get-tip-pool pool-id) err-not-found))
      (share (unwrap! (get-tip-share pool-id staff-id) err-not-found))
      (new-distributed (+ (get distributed-amount pool) final-amount))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (<= new-distributed (get total-amount pool)) err-insufficient-balance)
    
    (map-set tip-shares
      { pool-id: pool-id, staff-id: staff-id }
      (merge share { actual-amount: final-amount })
    )
    
    (map-set tip-pools
      { pool-id: pool-id }
      (merge pool { distributed-amount: new-distributed })
    )
    
    (ok true)
  )
)

(define-public (record-payment
  (staff-id uint)
  (pool-id uint)
  (amount uint)
  (payment-method (string-ascii 50))
)
  (let
    (
      (payment-id (var-get next-payment-id))
      (share (unwrap! (get-tip-share pool-id staff-id) err-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    (asserts! (is-eq amount (get actual-amount share)) err-invalid-input)
    (asserts! (not (get paid share)) err-already-distributed)
    
    (map-set payments
      { payment-id: payment-id }
      {
        staff-id: staff-id,
        pool-id: pool-id,
        amount: amount,
        payment-date: burn-block-height,
        payment-method: payment-method,
        processed: true
      }
    )
    
    (map-set tip-shares
      { pool-id: pool-id, staff-id: staff-id }
      (merge share { paid: true })
    )
    
    (var-set total-tips-distributed (+ (var-get total-tips-distributed) amount))
    (var-set next-payment-id (+ payment-id u1))
    (ok payment-id)
  )
)

(define-public (close-pool (pool-id uint))
  (let
    (
      (pool (unwrap! (get-tip-pool pool-id) err-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    (ok (map-set tip-pools
      { pool-id: pool-id }
      (merge pool { status: "closed" })
    ))
  )
)

(define-public (create-distribution-record
  (pool-id uint)
  (total-participants uint)
  (notes (string-ascii 200))
)
  (let
    (
      (distribution-id (var-get next-distribution-id))
      (pool (unwrap! (get-tip-pool pool-id) err-not-found))
    )
    (asserts! (is-authorized) err-unauthorized)
    
    (map-set distributions
      { distribution-id: distribution-id }
      {
        pool-id: pool-id,
        total-participants: total-participants,
        total-distributed: (get distributed-amount pool),
        distribution-date: burn-block-height,
        processed-by: tx-sender,
        notes: notes
      }
    )
    
    (var-set next-distribution-id (+ distribution-id u1))
    (ok distribution-id)
  )
)

;; Initialize contract owner as first manager and create default formula
(map-set authorized-managers { manager: contract-owner } { authorized: true })
(map-set formulas
  { formula-id: u1 }
  {
    name: "standard",
    hours-weight: u40,
    role-weight: u25,
    performance-weight: u20,
    seniority-weight: u15,
    active: true
  }
)

;; title: tip-pool-calculator-and-distributor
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

