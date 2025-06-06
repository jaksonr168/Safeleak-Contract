(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_REVEAL_TIME (err u103))
(define-constant ERR_TOO_EARLY (err u104))
(define-constant ERR_ALREADY_REVEALED (err u105))
(define-constant ERR_INVALID_KEY (err u106))

(define-data-var next-vault-id uint u1)
(define-data-var contract-paused bool false)

(define-map vaults
  { vault-id: uint }
  {
    creator: principal,
    encrypted-data: (string-ascii 2048),
    reveal-block: uint,
    revealed: bool,
    reveal-key: (optional (string-ascii 256)),
    title: (string-ascii 128),
    created-at: uint
  }
)

(define-map vault-access
  { vault-id: uint, user: principal }
  { granted: bool }
)

(define-map user-vaults
  { user: principal, vault-id: uint }
  { exists: bool }
)

(define-read-only (get-vault (vault-id uint))
  (map-get? vaults { vault-id: vault-id })
)

(define-read-only (get-next-vault-id)
  (var-get next-vault-id)
)

(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

(define-read-only (has-vault-access (vault-id uint) (user principal))
  (default-to false 
    (get granted (map-get? vault-access { vault-id: vault-id, user: user }))
  )
)

(define-read-only (is-vault-revealed (vault-id uint))
  (match (get-vault vault-id)
    vault (get revealed vault)
    false
  )
)

(define-read-only (can-reveal-vault (vault-id uint))
  (match (get-vault vault-id)
    vault (and 
            (>= stacks-block-height (get reveal-block vault))
            (not (get revealed vault))
          )
    false
  )
)

(define-read-only (get-vault-reveal-block (vault-id uint))
  (match (get-vault vault-id)
    vault (some (get reveal-block vault))
    none
  )
)

(define-public (create-vault 
  (encrypted-data (string-ascii 2048))
  (reveal-delay uint)
  (title (string-ascii 128))
)
  (let (
    (vault-id (var-get next-vault-id))
    (reveal-block (+ stacks-block-height reveal-delay))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (> reveal-delay u0) ERR_INVALID_REVEAL_TIME)
    (asserts! (< reveal-delay u52560) ERR_INVALID_REVEAL_TIME)
    
    (map-set vaults
      { vault-id: vault-id }
      {
        creator: tx-sender,
        encrypted-data: encrypted-data,
        reveal-block: reveal-block,
        revealed: false,
        reveal-key: none,
        title: title,
        created-at: stacks-block-height
      }
    )
    
    (map-set user-vaults
      { user: tx-sender, vault-id: vault-id }
      { exists: true }
    )
    
    (var-set next-vault-id (+ vault-id u1))
    (ok vault-id)
  )
)

(define-public (reveal-vault (vault-id uint) (reveal-key (string-ascii 256)))
  (let (
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (>= stacks-block-height (get reveal-block vault)) ERR_TOO_EARLY)
    (asserts! (not (get revealed vault)) ERR_ALREADY_REVEALED)
    (asserts! (> (len reveal-key) u0) ERR_INVALID_KEY)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault {
        revealed: true,
        reveal-key: (some reveal-key)
      })
    )
    
    (ok true)
  )
)

(define-public (grant-vault-access (vault-id uint) (user principal))
  (let (
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get creator vault)) ERR_UNAUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    
    (map-set vault-access
      { vault-id: vault-id, user: user }
      { granted: true }
    )
    
    (ok true)
  )
)

(define-public (revoke-vault-access (vault-id uint) (user principal))
  (let (
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get creator vault)) ERR_UNAUTHORIZED)
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    
    (map-delete vault-access { vault-id: vault-id, user: user })
    (ok true)
  )
)

(define-public (emergency-reveal (vault-id uint) (reveal-key (string-ascii 256)))
  (let (
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get creator vault)) ERR_UNAUTHORIZED)
    (asserts! (not (get revealed vault)) ERR_ALREADY_REVEALED)
    (asserts! (> (len reveal-key) u0) ERR_INVALID_KEY)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault {
        revealed: true,
        reveal-key: (some reveal-key)
      })
    )
    
    (ok true)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

(define-read-only (get-vault-public-info (vault-id uint))
  (match (get-vault vault-id)
    vault (some {
      vault-id: vault-id,
      creator: (get creator vault),
      title: (get title vault),
      created-at: (get created-at vault),
      reveal-block: (get reveal-block vault),
      revealed: (get revealed vault),
      can-reveal: (can-reveal-vault vault-id)
    })
    none
  )
)

(define-read-only (get-vault-data (vault-id uint))
  (let (
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
    (has-access (or 
                  (is-eq tx-sender (get creator vault))
                  (has-vault-access vault-id tx-sender)
                ))
  )
    (asserts! has-access ERR_UNAUTHORIZED)
    (ok {
      encrypted-data: (get encrypted-data vault),
      reveal-key: (get reveal-key vault),
      revealed: (get revealed vault)
    })
  )
)

(define-read-only (get-user-vault-count (user principal))
  (fold check-user-vault 
    (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20)
    { user: user, count: u0 }
  )
)

(define-private (check-user-vault (vault-id uint) (data { user: principal, count: uint }))
  (if (default-to false (get exists (map-get? user-vaults { user: (get user data), vault-id: vault-id })))
    { user: (get user data), count: (+ (get count data) u1) }
    data
  )
)