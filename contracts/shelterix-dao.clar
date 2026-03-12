;; Shelterix - Blockchain Emergency Shelter DAO
;; Single-contract implementation with no cross-contract calls or traits.
;; Core features: membership, shelters, requests, admin approvals,
;; simple proposals for toggling emergency mode, and donation pledges.

;; ---------------
;; Error Codes
;; ---------------
(define-constant ERR-NOT-INITIALIZED u100)
(define-constant ERR-NOT-ADMIN       u101)
(define-constant ERR-NOT-MEMBER      u102)
(define-constant ERR-ALREADY-INIT    u103)
(define-constant ERR-MEMBER-EXISTS   u104)
(define-constant ERR-MEMBER-NOT-FOUND u105)
(define-constant ERR-SHELTER-NOT-FOUND u110)
(define-constant ERR-BAD-CAPACITY    u111)
(define-constant ERR-REQUEST-NOT-FOUND u120)
(define-constant ERR-BAD-FAMILY-SIZE u121)
(define-constant ERR-CAPACITY-EXCEEDED u122)
(define-constant ERR-REQUEST-STATUS  u123)
(define-constant ERR-PROPOSAL-NOT-FOUND u130)
(define-constant ERR-ALREADY-VOTED   u131)
(define-constant ERR-PROPOSAL-CLOSED u132)
(define-constant ERR-NO-ACTION       u133)

;; ---------------
;; Status & Action Codes
;; ---------------
(define-constant STATUS-PENDING      u0)
(define-constant STATUS-APPROVED     u1)
(define-constant STATUS-REJECTED     u2)
(define-constant STATUS-CHECKED-IN   u3)
(define-constant STATUS-CHECKED-OUT  u4)

(define-constant KIND-SET-EMERGENCY  u1)

;; ---------------
;; Global Vars
;; ---------------
(define-data-var admin (optional principal) none)
(define-data-var emergency-mode bool false)

(define-data-var next-shelter-id  uint u1)
(define-data-var next-request-id  uint u1)
(define-data-var next-proposal-id uint u1)

;; ---------------
;; Data Maps
;; ---------------
;; Members keyed by principal
(define-map members principal
  {
    active: bool,
    joined-at: uint
  }
)

;; Shelters keyed by numeric id
(define-map shelters uint
  {
    name: (buff 32),
    capacity: uint,
    occupancy: uint,
    active: bool,
    manager: principal
  }
)

;; Requests keyed by numeric id
(define-map requests uint
  {
    requester: principal,
    family-size: uint,
    status: uint,
    shelter-id: (optional uint),
    created-at: uint
  }
)

;; Proposals keyed by numeric id
(define-map proposals uint
  {
    proposer: principal,
    kind: uint,
    param-bool: (optional bool),
    description: (buff 100),
    open: bool,
    created-at: uint,
    yes: uint,
    no: uint,
    executed: bool
  }
)

;; One vote per (proposal, voter)
(define-map votes { proposal: uint, voter: principal } bool)

;; Donation pledges (no token movement here)
(define-map donations principal uint)

;; ---------------
;; Read-only Helpers
;; ---------------
(define-read-only (is-initialized)
  (is-some (var-get admin))
)

(define-read-only (get-admin)
  (var-get admin)
)

(define-read-only (is-member (who principal))
  (match (map-get? members who)
    m (get active m)
    false
  )
)

(define-read-only (get-emergency-mode)
  (var-get emergency-mode)
)

(define-read-only (get-shelter (shelter-id uint))
  (map-get? shelters shelter-id)
)

(define-read-only (get-request (request-id uint))
  (map-get? requests request-id)
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-donation (who principal))
  (map-get? donations who)
)

;; ---------------
;; Private Guards
;; ---------------
(define-private (ensure-admin)
  (let ((ad (var-get admin)))
    (if (is-some ad)
        (if (is-eq tx-sender (unwrap-panic ad))
            (ok true)
            (err ERR-NOT-ADMIN))
        (err ERR-NOT-INITIALIZED)
    )
  )
)

(define-private (ensure-member (who principal))
  (match (map-get? members who)
    m (if (get active m) (ok true) (err ERR-NOT-MEMBER))
    (err ERR-NOT-MEMBER)
  )
)

;; ---------------
;; Bootstrap
;; ---------------
(define-public (init)
  (if (is-some (var-get admin))
      (err ERR-ALREADY-INIT)
      (begin
        (var-set admin (some tx-sender))
(map-set members tx-sender { active: true, joined-at: u0 })
        (ok true)
      )
  )
)

;; ---------------
;; Membership Management (admin)
;; ---------------
(define-public (add-member (who principal))
  (begin
    (try! (ensure-admin))
    (match (map-get? members who)
      m (err ERR-MEMBER-EXISTS)
      (begin
(map-set members who { active: true, joined-at: u0 })
        (ok true)
      )
    )
  )
)

(define-public (remove-member (who principal))
  (begin
    (try! (ensure-admin))
    (match (map-get? members who)
      m (begin
          (map-set members who { active: false, joined-at: (get joined-at m) })
          (ok true)
        )
      (err ERR-MEMBER-NOT-FOUND)
    )
  )
)

;; ---------------
;; Shelter Management (admin)
;; ---------------
(define-public (add-shelter (name (buff 32)) (capacity uint) (manager principal))
  (begin
    (try! (ensure-admin))
    (if (<= u0 capacity)
        (let ((id (var-get next-shelter-id)))
          (map-set shelters id {
            name: name,
            capacity: capacity,
            occupancy: u0,
            active: true,
            manager: manager
          })
          (var-set next-shelter-id (+ id u1))
          (ok id)
        )
        (err ERR-BAD-CAPACITY)
    )
  )
)

(define-public (set-shelter-active (shelter-id uint) (active bool))
  (begin
    (try! (ensure-admin))
    (match (map-get? shelters shelter-id)
      s (begin
          (map-set shelters shelter-id {
            name: (get name s),
            capacity: (get capacity s),
            occupancy: (get occupancy s),
            active: active,
            manager: (get manager s)
          })
          (ok true)
        )
      (err ERR-SHELTER-NOT-FOUND)
    )
  )
)

(define-public (set-shelter-capacity (shelter-id uint) (new-capacity uint))
  (begin
    (try! (ensure-admin))
    (match (map-get? shelters shelter-id)
      s (if (>= new-capacity (get occupancy s))
            (begin
              (map-set shelters shelter-id {
                name: (get name s),
                capacity: new-capacity,
                occupancy: (get occupancy s),
                active: (get active s),
                manager: (get manager s)
              })
              (ok true)
            )
            (err ERR-BAD-CAPACITY)
        )
      (err ERR-SHELTER-NOT-FOUND)
    )
  )
)

;; ---------------
;; Requests & Allocation
;; ---------------
(define-public (request-shelter (family-size uint))
  (if (> u0 family-size)
      (err ERR-BAD-FAMILY-SIZE)
      (let ((id (var-get next-request-id)))
        (map-set requests id {
          requester: tx-sender,
          family-size: family-size,
          status: STATUS-PENDING,
          shelter-id: none,
created-at: u0
        })
        (var-set next-request-id (+ id u1))
        (ok id)
      )
  )
)

(define-public (approve-request (request-id uint) (shelter-id uint))
  (begin
    (try! (ensure-admin))
    (match (map-get? requests request-id)
      r (if (is-eq (get status r) STATUS-PENDING)
            (match (map-get? shelters shelter-id)
              s (if (and (get active s)
                         (<= (+ (get occupancy s) (get family-size r)) (get capacity s)))
                    (begin
                      (map-set requests request-id {
                        requester: (get requester r),
                        family-size: (get family-size r),
                        status: STATUS-APPROVED,
                        shelter-id: (some shelter-id),
                        created-at: (get created-at r)
                      })
                      (map-set shelters shelter-id {
                        name: (get name s),
                        capacity: (get capacity s),
                        occupancy: (+ (get occupancy s) (get family-size r)),
                        active: (get active s),
                        manager: (get manager s)
                      })
                      (ok true)
                    )
                    (err ERR-CAPACITY-EXCEEDED)
                )
              (err ERR-SHELTER-NOT-FOUND)
            )
            (err ERR-REQUEST-STATUS)
        )
      (err ERR-REQUEST-NOT-FOUND)
    )
  )
)

(define-public (reject-request (request-id uint))
  (begin
    (try! (ensure-admin))
    (match (map-get? requests request-id)
      r (if (is-eq (get status r) STATUS-PENDING)
            (begin
              (map-set requests request-id {
                requester: (get requester r),
                family-size: (get family-size r),
                status: STATUS-REJECTED,
                shelter-id: (get shelter-id r),
                created-at: (get created-at r)
              })
              (ok true)
            )
            (err ERR-REQUEST-STATUS)
        )
      (err ERR-REQUEST-NOT-FOUND)
    )
  )
)

(define-public (check-in (request-id uint))
  (match (map-get? requests request-id)
    r (if (is-eq (get status r) STATUS-APPROVED)
          (begin
            (map-set requests request-id {
              requester: (get requester r),
              family-size: (get family-size r),
              status: STATUS-CHECKED-IN,
              shelter-id: (get shelter-id r),
              created-at: (get created-at r)
            })
            (ok true)
          )
          (err ERR-REQUEST-STATUS)
      )
    (err ERR-REQUEST-NOT-FOUND)
  )
)

(define-public (check-out (request-id uint))
  (match (map-get? requests request-id)
    r (if (is-eq (get status r) STATUS-CHECKED-IN)
          (let ((sid-opt (get shelter-id r)))
            (match sid-opt
              sid (match (map-get? shelters sid)
                    s (begin
                        (map-set requests request-id {
                          requester: (get requester r),
                          family-size: (get family-size r),
                          status: STATUS-CHECKED-OUT,
                          shelter-id: (some sid),
                          created-at: (get created-at r)
                        })
                        (map-set shelters sid {
                          name: (get name s),
                          capacity: (get capacity s),
                          occupancy: (- (get occupancy s) (get family-size r)),
                          active: (get active s),
                          manager: (get manager s)
                        })
                        (ok true)
                      )
                    (err ERR-SHELTER-NOT-FOUND)
                )
              (err ERR-SHELTER-NOT-FOUND)
            )
          )
          (err ERR-REQUEST-STATUS)
      )
    (err ERR-REQUEST-NOT-FOUND)
  )
)

;; ---------------
;; Donations (pledge only)
;; ---------------
(define-public (pledge (amount uint))
  (if (<= amount u0)
      (ok u0)
      (match (map-get? donations tx-sender)
        prev (let ((new (+ prev amount)))
               (map-set donations tx-sender new)
               (ok new))
        (begin
          (map-set donations tx-sender amount)
          (ok amount)
        )
      )
  )
)

;; ---------------
;; Governance: Proposals & Voting
;; ---------------
(define-public (create-proposal (kind uint) (param (optional bool)) (description (buff 100)))
  (begin
    (try! (ensure-member tx-sender))
    (if (is-eq kind KIND-SET-EMERGENCY)
        (let ((id (var-get next-proposal-id)))
          (map-set proposals id {
            proposer: tx-sender,
            kind: kind,
            param-bool: param,
            description: description,
            open: true,
created-at: u0,
            yes: u0,
            no: u0,
            executed: false
          })
          (var-set next-proposal-id (+ id u1))
          (ok id)
        )
        (err ERR-NO-ACTION)
    )
  )
)

(define-public (vote (proposal-id uint) (support bool))
  (begin
    (try! (ensure-member tx-sender))
    (match (map-get? proposals proposal-id)
      p (if (get open p)
            (if (is-some (map-get? votes { proposal: proposal-id, voter: tx-sender }))
                (err ERR-ALREADY-VOTED)
                (let (
                      (new-yes (if support (+ (get yes p) u1) (get yes p)))
                      (new-no  (if support (get no p) (+ (get no p) u1)))
                     )
                  (map-set votes { proposal: proposal-id, voter: tx-sender } true)
                  (map-set proposals proposal-id {
                    proposer: (get proposer p),
                    kind: (get kind p),
                    param-bool: (get param-bool p),
                    description: (get description p),
                    open: (get open p),
                    created-at: (get created-at p),
                    yes: new-yes,
                    no: new-no,
                    executed: (get executed p)
                  })
                  (ok true)
                )
            )
            (err ERR-PROPOSAL-CLOSED)
        )
      (err ERR-PROPOSAL-NOT-FOUND)
    )
  )
)

(define-public (finalize (proposal-id uint))
  (match (map-get? proposals proposal-id)
    p (if (get open p)
          (if (> (get yes p) (get no p))
              (if (is-eq (get kind p) KIND-SET-EMERGENCY)
                  (match (get param-bool p)
                    flag (begin
                           (var-set emergency-mode flag)
                           (map-set proposals proposal-id {
                             proposer: (get proposer p),
                             kind: (get kind p),
                             param-bool: (get param-bool p),
                             description: (get description p),
                             open: false,
                             created-at: (get created-at p),
                             yes: (get yes p),
                             no: (get no p),
                             executed: true
                           })
                           (ok true)
                         )
                    (err ERR-NO-ACTION)
                  )
                  (err ERR-NO-ACTION)
              )
              (begin
                (map-set proposals proposal-id {
                  proposer: (get proposer p),
                  kind: (get kind p),
                  param-bool: (get param-bool p),
                  description: (get description p),
                  open: false,
                  created-at: (get created-at p),
                  yes: (get yes p),
                  no: (get no p),
                  executed: false
                })
                (ok false)
              )
          )
          (err ERR-PROPOSAL-CLOSED)
      )
    (err ERR-PROPOSAL-NOT-FOUND)
  )
)

;; ---------------
;; Convenience Read-onlys
;; ---------------
(define-read-only (get-shelter-occupancy (shelter-id uint))
  (match (map-get? shelters shelter-id)
    s (some (get occupancy s))
    none
  )
)

(define-read-only (get-shelter-capacity (shelter-id uint))
  (match (map-get? shelters shelter-id)
    s (some (get capacity s))
    none
  )
)

(define-read-only (request-status (request-id uint))
  (match (map-get? requests request-id)
    r (some (get status r))
    none
  )
)
