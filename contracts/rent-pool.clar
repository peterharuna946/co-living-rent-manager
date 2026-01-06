;; Co-Living Rent Pool Manager
;; A transparent pooled rent payment system for shared housing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-payment-incomplete (err u106))
(define-constant err-already-paid (err u107))
(define-constant err-inactive-tenant (err u108))
(define-constant err-invalid-period (err u109))
(define-constant err-deadline-passed (err u110))

;; Data Variables
(define-data-var property-nonce uint u0)
(define-data-var tenant-nonce uint u0)
(define-data-var payment-nonce uint u0)

;; Data Maps

;; Property registry: tracks rental properties
(define-map properties
  { property-id: uint }
  {
    landlord: principal,
    monthly-rent: uint,
    current-period: uint,
    total-collected: uint,
    payment-deadline: uint,
    active: bool,
    created-at: uint
  }
)

;; Tenant registry: individual tenant information
(define-map tenants
  { tenant-id: uint }
  {
    tenant-address: principal,
    property-id: uint,
    rent-share: uint,
    total-paid: uint,
    active: bool,
    joined-at: uint
  }
)

;; Tenant lookup by address
(define-map tenant-by-address
  { address: principal, property-id: uint }
  { tenant-id: uint }
)

;; Payment records: track individual contributions
(define-map payments
  { payment-id: uint }
  {
    tenant-id: uint,
    property-id: uint,
    amount: uint,
    period: uint,
    paid-at: uint
  }
)

;; Period payment tracking: check if tenant paid for specific period
(define-map period-payments
  { tenant-id: uint, period: uint }
  { paid: bool, amount: uint }
)

;; Property period totals: accumulated payments per period
(define-map property-period-totals
  { property-id: uint, period: uint }
  { total-collected: uint, tenant-count: uint, payments-received: uint }
)

;; Withdrawal records
(define-map withdrawals
  { property-id: uint, period: uint }
  { amount: uint, withdrawn-at: uint, withdrawn-by: principal }
)

;; Property manager authorization
(define-map property-managers
  { manager: principal, property-id: uint }
  { authorized: bool }
)

;; Read-only functions

(define-read-only (get-property-details (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-tenant-info (tenant-id uint))
  (map-get? tenants { tenant-id: tenant-id })
)

(define-read-only (get-tenant-by-address (address principal) (property-id uint))
  (map-get? tenant-by-address { address: address, property-id: property-id })
)

(define-read-only (get-payment-record (payment-id uint))
  (map-get? payments { payment-id: payment-id })
)

(define-read-only (has-tenant-paid-period (tenant-id uint) (period uint))
  (default-to 
    { paid: false, amount: u0 }
    (map-get? period-payments { tenant-id: tenant-id, period: period })
  )
)

(define-read-only (get-period-totals (property-id uint) (period uint))
  (default-to
    { total-collected: u0, tenant-count: u0, payments-received: u0 }
    (map-get? property-period-totals { property-id: property-id, period: period })
  )
)

(define-read-only (get-withdrawal-record (property-id uint) (period uint))
  (map-get? withdrawals { property-id: property-id, period: period })
)

(define-read-only (is-property-manager (manager principal) (property-id uint))
  (default-to
    false
    (get authorized (map-get? property-managers { manager: manager, property-id: property-id }))
  )
)

(define-read-only (get-property-nonce)
  (var-get property-nonce)
)

(define-read-only (get-tenant-nonce)
  (var-get tenant-nonce)
)

(define-read-only (get-payment-nonce)
  (var-get payment-nonce)
)

;; Check if all tenants have paid for a period
(define-read-only (is-period-fully-paid (property-id uint) (period uint))
  (let
    (
      (period-data (get-period-totals property-id period))
      (tenant-count (get tenant-count period-data))
      (payments-received (get payments-received period-data))
    )
    (and (> tenant-count u0) (is-eq tenant-count payments-received))
  )
)

;; Public functions

;; Register a new rental property
(define-public (register-property (landlord principal) (monthly-rent uint) (payment-deadline uint))
  (let
    (
      (property-id (+ (var-get property-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> monthly-rent u0) err-invalid-amount)
    
    (map-set properties
      { property-id: property-id }
      {
        landlord: landlord,
        monthly-rent: monthly-rent,
        current-period: u1,
        total-collected: u0,
        payment-deadline: payment-deadline,
        active: true,
        created-at: stacks-block-height
      }
    )
    
    (map-set property-managers
      { manager: tx-sender, property-id: property-id }
      { authorized: true }
    )
    
    (var-set property-nonce property-id)
    (ok property-id)
  )
)

;; Add a tenant to a property
(define-public (add-tenant (property-id uint) (tenant-address principal) (rent-share uint))
  (let
    (
      (tenant-id (+ (var-get tenant-nonce) u1))
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (current-period (get current-period property))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-property-manager tx-sender property-id)) err-unauthorized)
    (asserts! (> rent-share u0) err-invalid-amount)
    (asserts! (is-none (map-get? tenant-by-address { address: tenant-address, property-id: property-id })) err-already-exists)
    
    (map-set tenants
      { tenant-id: tenant-id }
      {
        tenant-address: tenant-address,
        property-id: property-id,
        rent-share: rent-share,
        total-paid: u0,
        active: true,
        joined-at: stacks-block-height
      }
    )
    
    (map-set tenant-by-address
      { address: tenant-address, property-id: property-id }
      { tenant-id: tenant-id }
    )
    
    ;; Update tenant count for current period
    (let
      (
        (period-data (get-period-totals property-id current-period))
        (current-count (get tenant-count period-data))
      )
      (map-set property-period-totals
        { property-id: property-id, period: current-period }
        (merge period-data { tenant-count: (+ current-count u1) })
      )
    )
    
    (var-set tenant-nonce tenant-id)
    (ok tenant-id)
  )
)

;; Tenant contributes their rent share
(define-public (contribute-rent (property-id uint) (amount uint))
  (let
    (
      (tenant-lookup (unwrap! (map-get? tenant-by-address { address: tx-sender, property-id: property-id }) err-not-found))
      (tenant-id (get tenant-id tenant-lookup))
      (tenant (unwrap! (map-get? tenants { tenant-id: tenant-id }) err-not-found))
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (current-period (get current-period property))
      (payment-id (+ (var-get payment-nonce) u1))
      (period-payment (has-tenant-paid-period tenant-id current-period))
    )
    (asserts! (get active tenant) err-inactive-tenant)
    (asserts! (not (get paid period-payment)) err-already-paid)
    (asserts! (is-eq amount (get rent-share tenant)) err-invalid-amount)
    (asserts! (<= stacks-block-height (get payment-deadline property)) err-deadline-passed)
    
    ;; Transfer payment to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Record payment
    (map-set payments
      { payment-id: payment-id }
      {
        tenant-id: tenant-id,
        property-id: property-id,
        amount: amount,
        period: current-period,
        paid-at: stacks-block-height
      }
    )
    
    ;; Mark period as paid for tenant
    (map-set period-payments
      { tenant-id: tenant-id, period: current-period }
      { paid: true, amount: amount }
    )
    
    ;; Update tenant total
    (map-set tenants
      { tenant-id: tenant-id }
      (merge tenant { total-paid: (+ (get total-paid tenant) amount) })
    )
    
    ;; Update period totals
    (let
      (
        (period-data (get-period-totals property-id current-period))
        (new-total (+ (get total-collected period-data) amount))
        (new-payment-count (+ (get payments-received period-data) u1))
      )
      (map-set property-period-totals
        { property-id: property-id, period: current-period }
        {
          total-collected: new-total,
          tenant-count: (get tenant-count period-data),
          payments-received: new-payment-count
        }
      )
    )
    
    (var-set payment-nonce payment-id)
    (ok payment-id)
  )
)

;; Landlord withdraws collected rent
(define-public (withdraw-rent (property-id uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (current-period (get current-period property))
      (period-data (get-period-totals property-id current-period))
      (total-amount (get total-collected period-data))
    )
    (asserts! (is-eq tx-sender (get landlord property)) err-unauthorized)
    (asserts! (is-period-fully-paid property-id current-period) err-payment-incomplete)
    (asserts! (> total-amount u0) err-insufficient-funds)
    (asserts! (is-none (map-get? withdrawals { property-id: property-id, period: current-period })) err-already-exists)
    
    ;; Transfer funds to landlord
    (try! (as-contract (stx-transfer? total-amount tx-sender (get landlord property))))
    
    ;; Record withdrawal
    (map-set withdrawals
      { property-id: property-id, period: current-period }
      {
        amount: total-amount,
        withdrawn-at: stacks-block-height,
        withdrawn-by: tx-sender
      }
    )
    
    ;; Move to next period
    (map-set properties
      { property-id: property-id }
      (merge property { current-period: (+ current-period u1) })
    )
    
    (ok total-amount)
  )
)

;; Remove or deactivate a tenant
(define-public (remove-tenant (tenant-id uint))
  (let
    (
      (tenant (unwrap! (map-get? tenants { tenant-id: tenant-id }) err-not-found))
      (property-id (get property-id tenant))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-property-manager tx-sender property-id)) err-unauthorized)
    
    (map-set tenants
      { tenant-id: tenant-id }
      (merge tenant { active: false })
    )
    
    (ok true)
  )
)

;; Update monthly rent amount
(define-public (update-rent-amount (property-id uint) (new-rent uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-property-manager tx-sender property-id)) err-unauthorized)
    (asserts! (> new-rent u0) err-invalid-amount)
    
    (map-set properties
      { property-id: property-id }
      (merge property { monthly-rent: new-rent })
    )
    
    (ok true)
  )
)

;; Set payment deadline for a property
(define-public (set-payment-deadline (property-id uint) (new-deadline uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-property-manager tx-sender property-id)) err-unauthorized)
    
    (map-set properties
      { property-id: property-id }
      (merge property { payment-deadline: new-deadline })
    )
    
    (ok true)
  )
)

;; Advance to next billing period (admin only)
(define-public (advance-period (property-id uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (current-period (get current-period property))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (is-property-manager tx-sender property-id)) err-unauthorized)
    
    (map-set properties
      { property-id: property-id }
      (merge property { current-period: (+ current-period u1) })
    )
    
    (ok (+ current-period u1))
  )
)

;; Authorize property manager
(define-public (authorize-manager (manager principal) (property-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set property-managers
      { manager: manager, property-id: property-id }
      { authorized: true }
    )
    
    (ok true)
  )
)

;; Revoke property manager authorization
(define-public (revoke-manager (manager principal) (property-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set property-managers
      { manager: manager, property-id: property-id }
      { authorized: false }
    )
    
    (ok true)
  )
)

;; title: rent-pool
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

