(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_REVEAL_TIME (err u103))
(define-constant ERR_TOO_EARLY (err u104))
(define-constant ERR_ALREADY_REVEALED (err u105))
(define-constant ERR_INVALID_KEY (err u106))
(define-constant ERR_TRANSFER_NOT_FOUND (err u107))
(define-constant ERR_TRANSFER_EXPIRED (err u108))
(define-constant ERR_TRANSFER_ALREADY_EXISTS (err u109))
(define-constant ERR_INVALID_RECIPIENT (err u110))
(define-constant ERR_INVALID_EXPIRY (err u111))
(define-constant ERR_TRANSFER_ALREADY_ACCEPTED (err u112))

(define-data-var next-vault-id uint u1)
(define-data-var contract-paused bool false)
(define-data-var next-transfer-id uint u1)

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

(define-map vault-transfers
  { transfer-id: uint }
  {
    vault-id: uint,
    from-user: principal,
    to-user: principal,
    expires-at: uint,
    accepted: bool,
    created-at: uint
  }
)

(define-map pending-transfers
  { vault-id: uint }
  { transfer-id: uint }
)

(define-map user-transfer-history
  { user: principal, transfer-id: uint }
  { incoming: bool }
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

(define-read-only (get-transfer (transfer-id uint))
  (map-get? vault-transfers { transfer-id: transfer-id })
)

(define-read-only (get-pending-transfer (vault-id uint))
  (match (map-get? pending-transfers { vault-id: vault-id })
    pending-data (get-transfer (get transfer-id pending-data))
    none
  )
)

(define-read-only (is-transfer-valid (transfer-id uint))
  (match (get-transfer transfer-id)
    transfer (and 
               (< stacks-block-height (get expires-at transfer))
               (not (get accepted transfer))
             )
    false
  )
)

(define-read-only (can-accept-transfer (transfer-id uint) (user principal))
  (match (get-transfer transfer-id)
    transfer (and 
               (is-eq user (get to-user transfer))
               (is-transfer-valid transfer-id)
             )
    false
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

(define-public (initiate-vault-transfer 
  (vault-id uint) 
  (to-user principal) 
  (expiry-blocks uint)
)
  (let (
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
    (transfer-id (var-get next-transfer-id))
    (expires-at (+ stacks-block-height expiry-blocks))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender (get creator vault)) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq tx-sender to-user)) ERR_INVALID_RECIPIENT)
    (asserts! (> expiry-blocks u0) ERR_INVALID_EXPIRY)
    (asserts! (< expiry-blocks u8760) ERR_INVALID_EXPIRY)
    (asserts! (is-none (get-pending-transfer vault-id)) ERR_TRANSFER_ALREADY_EXISTS)
    
    (map-set vault-transfers
      { transfer-id: transfer-id }
      {
        vault-id: vault-id,
        from-user: tx-sender,
        to-user: to-user,
        expires-at: expires-at,
        accepted: false,
        created-at: stacks-block-height
      }
    )
    
    (map-set pending-transfers
      { vault-id: vault-id }
      { transfer-id: transfer-id }
    )
    
    (map-set user-transfer-history
      { user: tx-sender, transfer-id: transfer-id }
      { incoming: false }
    )
    
    (map-set user-transfer-history
      { user: to-user, transfer-id: transfer-id }
      { incoming: true }
    )
    
    (var-set next-transfer-id (+ transfer-id u1))
    (ok transfer-id)
  )
)

(define-public (accept-vault-transfer (transfer-id uint))
  (let (
    (transfer (unwrap! (get-transfer transfer-id) ERR_TRANSFER_NOT_FOUND))
    (vault-id (get vault-id transfer))
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
    (from-user (get from-user transfer))
    (to-user (get to-user transfer))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender to-user) ERR_UNAUTHORIZED)
    (asserts! (is-transfer-valid transfer-id) ERR_TRANSFER_EXPIRED)
    (asserts! (not (get accepted transfer)) ERR_TRANSFER_ALREADY_ACCEPTED)
    
    (map-set vaults
      { vault-id: vault-id }
      (merge vault { creator: to-user })
    )
    
    (map-set vault-transfers
      { transfer-id: transfer-id }
      (merge transfer { accepted: true })
    )
    
    (map-delete pending-transfers { vault-id: vault-id })
    
    (map-delete user-vaults { user: from-user, vault-id: vault-id })
    
    (map-set user-vaults
      { user: to-user, vault-id: vault-id }
      { exists: true }
    )
    
    (ok true)
  )
)

(define-public (cancel-vault-transfer (vault-id uint))
  (let (
    (vault (unwrap! (get-vault vault-id) ERR_NOT_FOUND))
    (pending-data (unwrap! (map-get? pending-transfers { vault-id: vault-id }) ERR_TRANSFER_NOT_FOUND))
    (transfer-id (get transfer-id pending-data))
    (transfer (unwrap! (get-transfer transfer-id) ERR_TRANSFER_NOT_FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender (get creator vault)) ERR_UNAUTHORIZED)
    (asserts! (not (get accepted transfer)) ERR_TRANSFER_ALREADY_ACCEPTED)
    
    (map-delete vault-transfers { transfer-id: transfer-id })
    (map-delete pending-transfers { vault-id: vault-id })
    
    (ok true)
  )
)

(define-public (reject-vault-transfer (transfer-id uint))
  (let (
    (transfer (unwrap! (get-transfer transfer-id) ERR_TRANSFER_NOT_FOUND))
    (vault-id (get vault-id transfer))
    (to-user (get to-user transfer))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender to-user) ERR_UNAUTHORIZED)
    (asserts! (not (get accepted transfer)) ERR_TRANSFER_ALREADY_ACCEPTED)
    
    (map-delete vault-transfers { transfer-id: transfer-id })
    (map-delete pending-transfers { vault-id: vault-id })
    
    (ok true)
  )
)

(define-public (cleanup-expired-transfer (vault-id uint))
  (let (
    (pending-data (unwrap! (map-get? pending-transfers { vault-id: vault-id }) ERR_TRANSFER_NOT_FOUND))
    (transfer-id (get transfer-id pending-data))
    (transfer (unwrap! (get-transfer transfer-id) ERR_TRANSFER_NOT_FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR_UNAUTHORIZED)
    (asserts! (>= stacks-block-height (get expires-at transfer)) ERR_TOO_EARLY)
    (asserts! (not (get accepted transfer)) ERR_TRANSFER_ALREADY_ACCEPTED)
    
    (map-delete vault-transfers { transfer-id: transfer-id })
    (map-delete pending-transfers { vault-id: vault-id })
    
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

(define-read-only (get-user-pending-transfers (user principal))
  (fold check-pending-transfer
    (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20)
    { user: user, count: u0 }
  )
)

(define-private (check-pending-transfer (transfer-id uint) (data { user: principal, count: uint }))
  (let (
    (user (get user data))
    (count (get count data))
  )
    (match (get-transfer transfer-id)
      transfer (if (and 
                     (is-eq user (get to-user transfer))
                     (not (get accepted transfer))
                     (< stacks-block-height (get expires-at transfer))
                   )
                 { user: user, count: (+ count u1) }
                 data
               )
      data
    )
  )
)

(define-read-only (get-transfer-details (transfer-id uint))
  (match (get-transfer transfer-id)
    transfer (some {
      transfer-id: transfer-id,
      vault-id: (get vault-id transfer),
      from-user: (get from-user transfer),
      to-user: (get to-user transfer),
      expires-at: (get expires-at transfer),
      accepted: (get accepted transfer),
      created-at: (get created-at transfer),
      is-valid: (is-transfer-valid transfer-id),
      blocks-until-expiry: (if (< stacks-block-height (get expires-at transfer))
                             (some (- (get expires-at transfer) stacks-block-height))
                             none)
    })
    none
  )
)