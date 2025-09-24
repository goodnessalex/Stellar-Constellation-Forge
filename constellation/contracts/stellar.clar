;; Define error constants
(define-constant ERR-UNAUTHORIZED-NAVIGATOR (err u100))
(define-constant ERR-DEPLETED-RESERVES (err u101))
(define-constant ERR-CONSTELLATION-MISSING (err u102))
(define-constant ERR-CONSTELLATION-DORMANT (err u103))
(define-constant ERR-INVALID-MAGNITUDE (err u104))
(define-constant ERR-THRESHOLD-UNMET (err u105))
(define-constant ERR-CONSTELLATION-EXISTS (err u106))

;; Storage for constellation data
(define-map stellar-constellations 
  { constellation-id: uint }
  {
    navigator: principal,
    beacon-name: (string-utf8 100),
    mission-brief: (string-utf8 500),
    target-magnitude: uint,
    accumulated-energy: uint,
    expiration-cycle: uint,
    is-luminous: bool
  }
)

;; Mapping to track individual energy contributions
(define-map energy-deposits 
  { constellation-id: uint, contributor: principal }
  { energy-amount: uint }
)

;; Counter for constellation IDs
(define-data-var next-constellation-id uint u0)

;; Check if caller is constellation navigator
(define-private (is-constellation-navigator (constellation-id uint))
  (match (map-get? stellar-constellations { constellation-id: constellation-id })
    constellation 
      (if (is-eq tx-sender (get navigator constellation))
        (ok true)
        ERR-UNAUTHORIZED-NAVIGATOR)
    ERR-CONSTELLATION-MISSING
  )
)

;; Create a new stellar constellation venture
(define-public (forge-constellation 
  (beacon-name (string-utf8 100))
  (mission-brief (string-utf8 500))
  (target-magnitude uint)
  (expiration-cycle uint)
)
  (begin
    ;; Validate target magnitude and expiration cycle
    (asserts! (> target-magnitude u0) ERR-INVALID-MAGNITUDE)
    (asserts! (> expiration-cycle block-height) ERR-INVALID-MAGNITUDE)

    ;; Increment constellation ID
    (let 
      (
        (constellation-id (var-get next-constellation-id))
      )
      ;; Create constellation entry
      (map-set stellar-constellations 
        { constellation-id: constellation-id }
        {
          navigator: tx-sender,
          beacon-name: beacon-name,
          mission-brief: mission-brief,
          target-magnitude: target-magnitude,
          accumulated-energy: u0,
          expiration-cycle: expiration-cycle,
          is-luminous: true
        }
      )
      
      ;; Increment constellation ID for next use
      (var-set next-constellation-id (+ constellation-id u1))
      
      ;; Return the constellation ID
      (ok constellation-id)
    )
  )
)

;; Channel energy to a specific constellation
(define-public (channel-energy (constellation-id uint) (energy-amount uint))
  (let 
    (
      (constellation (unwrap! 
        (map-get? stellar-constellations { constellation-id: constellation-id }) 
        ERR-CONSTELLATION-MISSING
      ))
      (current-deposit 
        (default-to { energy-amount: u0 } 
          (map-get? energy-deposits { constellation-id: constellation-id, contributor: tx-sender })
        )
      )
    )
    ;; Validate constellation is luminous and not expired
    (asserts! (get is-luminous constellation) ERR-CONSTELLATION-DORMANT)
    (asserts! (< block-height (get expiration-cycle constellation)) ERR-CONSTELLATION-DORMANT)
    (asserts! (> energy-amount u0) ERR-INVALID-MAGNITUDE)

    ;; Update constellation total and individual deposit
    (map-set stellar-constellations 
      { constellation-id: constellation-id }
      (merge constellation { 
        accumulated-energy: (+ (get accumulated-energy constellation) energy-amount) 
      })
    )

    ;; Update or create deposit record
    (map-set energy-deposits 
      { constellation-id: constellation-id, contributor: tx-sender }
      { energy-amount: (+ (get energy-amount current-deposit) energy-amount) }
    )

    ;; Transfer STX tokens to contract
    (try! (stx-transfer? energy-amount tx-sender (as-contract tx-sender)))

    (ok energy-amount)
  )
)

;; Harvest accumulated energy if constellation threshold is met
(define-public (harvest-energy (constellation-id uint))
  (let 
    (
      (constellation (unwrap! 
        (map-get? stellar-constellations { constellation-id: constellation-id }) 
        ERR-CONSTELLATION-MISSING
      ))
    )
    ;; Validate constellation navigator
    (try! (is-constellation-navigator constellation-id))
    
    ;; Validate constellation is luminous and threshold met
    (asserts! (get is-luminous constellation) ERR-CONSTELLATION-DORMANT)
    (asserts! 
      (>= (get accumulated-energy constellation) (get target-magnitude constellation)) 
      ERR-THRESHOLD-UNMET
    )

    ;; Mark constellation as dormant
    (map-set stellar-constellations 
      { constellation-id: constellation-id }
      (merge constellation { is-luminous: false })
    )

    ;; Transfer energy to constellation navigator
    (try! 
      (as-contract 
        (stx-transfer? 
          (get accumulated-energy constellation) 
          tx-sender 
          (get navigator constellation)
        )
      )
    )
    
    (ok (get accumulated-energy constellation))
  )
)

;; Reclaim energy deposits if constellation threshold is not met by expiration
(define-public (reclaim-energy (constellation-id uint))
  (let 
    (
      (constellation (unwrap! 
        (map-get? stellar-constellations { constellation-id: constellation-id }) 
        ERR-CONSTELLATION-MISSING
      ))
      (deposit (unwrap! 
        (map-get? energy-deposits { 
          constellation-id: constellation-id, 
          contributor: tx-sender 
        }) 
        ERR-DEPLETED-RESERVES
      ))
    )
    ;; Validate constellation is expired and threshold not met
    (asserts! (>= block-height (get expiration-cycle constellation)) ERR-CONSTELLATION-DORMANT)
    (asserts! 
      (< (get accumulated-energy constellation) (get target-magnitude constellation)) 
      ERR-THRESHOLD-UNMET
    )

    ;; Remove deposit record
    (map-delete energy-deposits 
      { constellation-id: constellation-id, contributor: tx-sender }
    )

    ;; Transfer reclaimed energy back to contributor
    (try! 
      (as-contract 
        (stx-transfer? 
          (get energy-amount deposit) 
          tx-sender 
          tx-sender
        )
      )
    )
    
    (ok (get energy-amount deposit))
  )
)

;; Get constellation details
(define-read-only (get-constellation-details (constellation-id uint))
  (map-get? stellar-constellations { constellation-id: constellation-id })
)

;; Get contributor's energy deposit
(define-read-only (get-energy-deposit (constellation-id uint) (contributor principal))
  (map-get? energy-deposits { 
    constellation-id: constellation-id, 
    contributor: contributor 
  })
)
