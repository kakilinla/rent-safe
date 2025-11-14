;; RentSafe - Real Estate Rental Escrow Smart Contract
;; A decentralized rental management system for tenant-landlord agreements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-not-authorized (err u100))
(define-constant err-lease-not-found (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-lease-already-active (err u103))
(define-constant err-lease-not-active (err u104))
(define-constant err-payment-already-made (err u105))
(define-constant err-insufficient-balance (err u106))
(define-constant err-dispute-already-exists (err u107))
(define-constant err-no-active-dispute (err u108))
(define-constant err-invalid-arbitrator (err u109))
(define-constant err-lease-expired (err u110))
(define-constant err-security-already-deposited (err u111))
(define-constant err-security-not-deposited (err u112))
(define-constant err-invalid-lease-term (err u113))

;; Data Variables
(define-data-var lease-nonce uint u0)
(define-data-var dispute-nonce uint u0)

;; Data Maps
(define-map leases
  { lease-id: uint }
  {
    landlord: principal,
    tenant: principal,
    monthly-rent: uint,
    security-deposit: uint,
    lease-duration: uint,
    start-block: uint,
    end-block: uint,
    is-active: bool,
    is-terminated: bool,
    security-deposited: bool,
    total-paid: uint
  }
)

(define-map payment-records
  { lease-id: uint, payment-period: uint }
  {
    amount: uint,
    paid-at-block: uint,
    is-released: bool,
    released-at-block: uint
  }
)

(define-map security-deposits
  { lease-id: uint }
  {
    amount: uint,
    deposited-at-block: uint,
    is-claimed: bool,
    claim-amount: uint,
    returned-amount: uint
  }
)

(define-map disputes
  { dispute-id: uint }
  {
    lease-id: uint,
    initiator: principal,
    dispute-type: (string-ascii 50),
    arbitrator: (optional principal),
    is-resolved: bool,
    resolution: (optional (string-ascii 200)),
    landlord-awarded: uint,
    tenant-awarded: uint,
    created-at-block: uint
  }
)

(define-map lease-disputes
  { lease-id: uint }
  { dispute-id: uint, has-active-dispute: bool }
)

;; Private Functions
(define-private (is-landlord (lease-id uint) (caller principal))
  (match (map-get? leases { lease-id: lease-id })
    lease (is-eq (get landlord lease) caller)
    false
  )
)

(define-private (is-tenant (lease-id uint) (caller principal))
  (match (map-get? leases { lease-id: lease-id })
    lease (is-eq (get tenant lease) caller)
    false
  )
)

(define-private (is-lease-participant (lease-id uint) (caller principal))
  (or (is-landlord lease-id caller) (is-tenant lease-id caller))
)

(define-private (calculate-end-block (start-block uint) (duration-months uint))
  (+ start-block (* duration-months u4320))
)

;; Public Functions

;; Initialize a new lease agreement
(define-public (initialize-lease 
    (tenant principal) 
    (monthly-rent uint) 
    (security-deposit uint) 
    (lease-duration uint)
  )
  (let
    (
      (new-lease-id (+ (var-get lease-nonce) u1))
    )
    (asserts! (> monthly-rent u0) err-invalid-amount)
    (asserts! (> security-deposit u0) err-invalid-amount)
    (asserts! (> lease-duration u0) err-invalid-lease-term)
    (asserts! (not (is-eq tx-sender tenant)) err-not-authorized)
    
    (map-set leases
      { lease-id: new-lease-id }
      {
        landlord: tx-sender,
        tenant: tenant,
        monthly-rent: monthly-rent,
        security-deposit: security-deposit,
        lease-duration: lease-duration,
        start-block: u0,
        end-block: u0,
        is-active: false,
        is-terminated: false,
        security-deposited: false,
        total-paid: u0
      }
    )
    
    (var-set lease-nonce new-lease-id)
    (ok new-lease-id)
  )
)

;; Tenant deposits security deposit
(define-public (deposit-security (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (security-amount (get security-deposit lease))
    )
    (asserts! (is-tenant lease-id tx-sender) err-not-authorized)
    (asserts! (not (get security-deposited lease)) err-security-already-deposited)
    (asserts! (not (get is-active lease)) err-lease-already-active)
    
    (try! (stx-transfer? security-amount tx-sender (as-contract tx-sender)))
    
    (map-set security-deposits
      { lease-id: lease-id }
      {
        amount: security-amount,
        deposited-at-block: stacks-block-height,
        is-claimed: false,
        claim-amount: u0,
        returned-amount: u0
      }
    )
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease { security-deposited: true })
    )
    
    (ok true)
  )
)

;; Activate the lease (landlord initiates after security deposit)
(define-public (activate-lease (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (end-block (calculate-end-block stacks-block-height (get lease-duration lease)))
    )
    (asserts! (is-landlord lease-id tx-sender) err-not-authorized)
    (asserts! (get security-deposited lease) err-security-not-deposited)
    (asserts! (not (get is-active lease)) err-lease-already-active)
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease {
        is-active: true,
        start-block: stacks-block-height,
        end-block: end-block
      })
    )
    
    (ok true)
  )
)

;; Tenant deposits monthly rent
(define-public (deposit-rent (lease-id uint) (payment-period uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (rent-amount (get monthly-rent lease))
    )
    (asserts! (is-tenant lease-id tx-sender) err-not-authorized)
    (asserts! (get is-active lease) err-lease-not-active)
    (asserts! (not (get is-terminated lease)) err-lease-not-active)
    (asserts! (is-none (map-get? payment-records { lease-id: lease-id, payment-period: payment-period })) err-payment-already-made)
    
    (try! (stx-transfer? rent-amount tx-sender (as-contract tx-sender)))
    
    (map-set payment-records
      { lease-id: lease-id, payment-period: payment-period }
      {
        amount: rent-amount,
        paid-at-block: stacks-block-height,
        is-released: false,
        released-at-block: u0
      }
    )
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease { total-paid: (+ (get total-paid lease) rent-amount) })
    )
    
    (ok true)
  )
)

;; Release payment to landlord
(define-public (release-payment (lease-id uint) (payment-period uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (payment (unwrap! (map-get? payment-records { lease-id: lease-id, payment-period: payment-period }) err-lease-not-found))
      (landlord (get landlord lease))
    )
    (asserts! (or (is-landlord lease-id tx-sender) (is-eq tx-sender contract-owner)) err-not-authorized)
    (asserts! (not (get is-released payment)) err-payment-already-made)
    
    (try! (as-contract (stx-transfer? (get amount payment) tx-sender landlord)))
    
    (map-set payment-records
      { lease-id: lease-id, payment-period: payment-period }
      (merge payment {
        is-released: true,
        released-at-block: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Initiate a dispute
(define-public (initiate-dispute (lease-id uint) (dispute-type (string-ascii 50)))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (new-dispute-id (+ (var-get dispute-nonce) u1))
      (existing-dispute (map-get? lease-disputes { lease-id: lease-id }))
    )
    (asserts! (is-lease-participant lease-id tx-sender) err-not-authorized)
    (asserts! (get is-active lease) err-lease-not-active)
    (asserts! (or (is-none existing-dispute) (not (get has-active-dispute (unwrap-panic existing-dispute)))) err-dispute-already-exists)
    
    (map-set disputes
      { dispute-id: new-dispute-id }
      {
        lease-id: lease-id,
        initiator: tx-sender,
        dispute-type: dispute-type,
        arbitrator: none,
        is-resolved: false,
        resolution: none,
        landlord-awarded: u0,
        tenant-awarded: u0,
        created-at-block: stacks-block-height
      }
    )
    
    (map-set lease-disputes
      { lease-id: lease-id }
      { dispute-id: new-dispute-id, has-active-dispute: true }
    )
    
    (var-set dispute-nonce new-dispute-id)
    (ok new-dispute-id)
  )
)

;; Assign arbitrator to dispute
(define-public (assign-arbitrator (dispute-id uint) (arbitrator principal))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) err-lease-not-found))
      (lease-id (get lease-id dispute))
    )
    (asserts! (is-lease-participant lease-id tx-sender) err-not-authorized)
    (asserts! (not (is-lease-participant lease-id arbitrator)) err-invalid-arbitrator)
    (asserts! (not (get is-resolved dispute)) err-no-active-dispute)
    
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute { arbitrator: (some arbitrator) })
    )
    
    (ok true)
  )
)

;; Resolve dispute (arbitrator decision)
(define-public (resolve-dispute 
    (dispute-id uint) 
    (resolution (string-ascii 200)) 
    (landlord-award uint) 
    (tenant-award uint)
  )
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) err-lease-not-found))
      (lease-id (get lease-id dispute))
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (arbitrator-principal (unwrap! (get arbitrator dispute) err-invalid-arbitrator))
      (landlord (get landlord lease))
      (tenant (get tenant lease))
    )
    (asserts! (is-eq tx-sender arbitrator-principal) err-not-authorized)
    (asserts! (not (get is-resolved dispute)) err-no-active-dispute)
    
    (if (> landlord-award u0)
      (try! (as-contract (stx-transfer? landlord-award tx-sender landlord)))
      true
    )
    
    (if (> tenant-award u0)
      (try! (as-contract (stx-transfer? tenant-award tx-sender tenant)))
      true
    )
    
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute {
        is-resolved: true,
        resolution: (some resolution),
        landlord-awarded: landlord-award,
        tenant-awarded: tenant-award
      })
    )
    
    (map-set lease-disputes
      { lease-id: lease-id }
      { dispute-id: dispute-id, has-active-dispute: false }
    )
    
    (ok true)
  )
)

;; Landlord claims security deposit for damages
(define-public (claim-security-deposit (lease-id uint) (claim-amount uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (security (unwrap! (map-get? security-deposits { lease-id: lease-id }) err-security-not-deposited))
    )
    (asserts! (is-landlord lease-id tx-sender) err-not-authorized)
    (asserts! (or (not (get is-active lease)) (>= stacks-block-height (get end-block lease))) err-lease-not-active)
    (asserts! (not (get is-claimed security)) err-security-already-deposited)
    (asserts! (<= claim-amount (get amount security)) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? claim-amount tx-sender (get landlord lease))))
    
    (map-set security-deposits
      { lease-id: lease-id }
      (merge security {
        is-claimed: true,
        claim-amount: claim-amount
      })
    )
    
    (ok true)
  )
)

;; Return security deposit to tenant
(define-public (return-security-deposit (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (security (unwrap! (map-get? security-deposits { lease-id: lease-id }) err-security-not-deposited))
      (return-amount (- (get amount security) (get claim-amount security)))
    )
    (asserts! (is-landlord lease-id tx-sender) err-not-authorized)
    (asserts! (or (not (get is-active lease)) (>= stacks-block-height (get end-block lease))) err-lease-not-active)
    (asserts! (> return-amount u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? return-amount tx-sender (get tenant lease))))
    
    (map-set security-deposits
      { lease-id: lease-id }
      (merge security { returned-amount: return-amount })
    )
    
    (ok true)
  )
)

;; Terminate lease early
(define-public (terminate-lease (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
    )
    (asserts! (is-landlord lease-id tx-sender) err-not-authorized)
    (asserts! (get is-active lease) err-lease-not-active)
    (asserts! (not (get is-terminated lease)) err-lease-not-active)
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease { is-terminated: true, is-active: false })
    )
    
    (ok true)
  )
)

;; Extend lease duration
(define-public (extend-lease (lease-id uint) (additional-months uint))
  (let
    (
      (lease (unwrap! (map-get? leases { lease-id: lease-id }) err-lease-not-found))
      (new-end-block (+ (get end-block lease) (* additional-months u4320)))
    )
    (asserts! (is-landlord lease-id tx-sender) err-not-authorized)
    (asserts! (get is-active lease) err-lease-not-active)
    (asserts! (> additional-months u0) err-invalid-lease-term)
    
    (map-set leases
      { lease-id: lease-id }
      (merge lease { end-block: new-end-block })
    )
    
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-lease-details (lease-id uint))
  (ok (map-get? leases { lease-id: lease-id }))
)

(define-read-only (get-payment-record (lease-id uint) (payment-period uint))
  (ok (map-get? payment-records { lease-id: lease-id, payment-period: payment-period }))
)

(define-read-only (get-security-deposit-info (lease-id uint))
  (ok (map-get? security-deposits { lease-id: lease-id }))
)

(define-read-only (get-dispute-info (dispute-id uint))
  (ok (map-get? disputes { dispute-id: dispute-id }))
)

(define-read-only (get-lease-dispute (lease-id uint))
  (ok (map-get? lease-disputes { lease-id: lease-id }))
)

(define-read-only (get-current-lease-nonce)
  (ok (var-get lease-nonce))
)

(define-read-only (verify-landlord (lease-id uint) (caller principal))
  (ok (is-landlord lease-id caller))
)

(define-read-only (verify-tenant (lease-id uint) (caller principal))
  (ok (is-tenant lease-id caller))
)

(define-read-only (is-lease-active (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease (ok (and (get is-active lease) (not (get is-terminated lease))))
    err-lease-not-found
  )
)

;; title: rent-safe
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

