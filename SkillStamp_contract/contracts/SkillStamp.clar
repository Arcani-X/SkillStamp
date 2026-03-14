;; title: SkillStamp
;; version: 1.0.0
;; summary: Peer-attested on-chain credentials and micro-certifications
;; description: SkillStamp validates professional competencies through peer-attested
;;   on-chain credentials. Issuers can create skills, attest to recipients' competencies,
;;   and recipients can revoke or manage their credentials.

;; =====================
;; Constants
;; =====================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SKILL-NOT-FOUND (err u101))
(define-constant ERR-CREDENTIAL-NOT-FOUND (err u102))
(define-constant ERR-ALREADY-ATTESTED (err u103))
(define-constant ERR-SELF-ATTESTATION (err u104))
(define-constant ERR-CREDENTIAL-REVOKED (err u105))
(define-constant ERR-INVALID-INPUT (err u106))
(define-constant ERR-ISSUER-NOT-REGISTERED (err u107))
(define-constant ERR-ALREADY-REGISTERED (err u108))
(define-constant ERR-SKILL-EXISTS (err u109))
(define-constant ERR-THRESHOLD-NOT-MET (err u110))

;; Credential status
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-REVOKED u2)

;; =====================
;; Data Variables
;; =====================

;; Auto-incrementing IDs
(define-data-var next-skill-id uint u1)
(define-data-var next-credential-id uint u1)

;; =====================
;; Data Maps
;; =====================

;; Registered issuers (organizations or individuals who can create skills and attest)
(define-map issuers
  principal
  {
    name: (string-utf8 64),
    registered-at: uint,
    active: bool
  }
)

;; Skill definitions
(define-map skills
  uint  ;; skill-id
  {
    name: (string-utf8 64),
    description: (string-utf8 256),
    category: (string-utf8 32),
    creator: principal,
    created-at: uint,
    attestation-threshold: uint,  ;; min attestations needed for "verified" status
    active: bool
  }
)

;; Credentials: a specific attestation of a skill to a recipient
(define-map credentials
  uint  ;; credential-id
  {
    skill-id: uint,
    recipient: principal,
    issued-at: uint,
    status: uint,
    attestation-count: uint
  }
)

;; Track individual attestations (who attested which credential)
(define-map attestations
  { credential-id: uint, attester: principal }
  {
    attested-at: uint
  }
)

;; Lookup: recipient + skill -> credential-id (for quick lookups)
(define-map recipient-skill-credential
  { recipient: principal, skill-id: uint }
  uint  ;; credential-id
)

;; Track skill count per issuer
(define-map issuer-skill-count
  principal
  uint
)

;; Track credential count per recipient
(define-map recipient-credential-count
  principal
  uint
)

;; =====================
;; Private Functions
;; =====================

;; Check if a principal is a registered and active issuer
(define-private (is-active-issuer (who principal))
  (match (map-get? issuers who)
    issuer-data (get active issuer-data)
    false
  )
)

;; =====================
;; Public Functions
;; =====================

;; Register as an issuer (anyone can register)
(define-public (register-issuer (name (string-utf8 64)))
  (begin
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? issuers tx-sender)) ERR-ALREADY-REGISTERED)
    (map-set issuers tx-sender {
      name: name,
      registered-at: stacks-block-height,
      active: true
    })
    (ok true)
  )
)

;; Create a new skill definition (only registered issuers)
(define-public (create-skill
    (name (string-utf8 64))
    (description (string-utf8 256))
    (category (string-utf8 32))
    (attestation-threshold uint)
  )
  (let
    (
      (skill-id (var-get next-skill-id))
      (current-count (default-to u0 (map-get? issuer-skill-count tx-sender)))
    )
    (asserts! (is-active-issuer tx-sender) ERR-ISSUER-NOT-REGISTERED)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> attestation-threshold u0) ERR-INVALID-INPUT)

    (map-set skills skill-id {
      name: name,
      description: description,
      category: category,
      creator: tx-sender,
      created-at: stacks-block-height,
      attestation-threshold: attestation-threshold,
      active: true
    })

    (map-set issuer-skill-count tx-sender (+ current-count u1))
    (var-set next-skill-id (+ skill-id u1))
    (ok skill-id)
  )
)

;; Issue a credential (create a credential for a recipient for a specific skill)
(define-public (issue-credential (skill-id uint) (recipient principal))
  (let
    (
      (credential-id (var-get next-credential-id))
      (current-count (default-to u0 (map-get? recipient-credential-count recipient)))
    )
    ;; Validate
    (asserts! (is-active-issuer tx-sender) ERR-ISSUER-NOT-REGISTERED)
    (asserts! (not (is-eq tx-sender recipient)) ERR-SELF-ATTESTATION)
    (asserts! (is-some (map-get? skills skill-id)) ERR-SKILL-NOT-FOUND)
    (asserts! (is-none (map-get? recipient-skill-credential { recipient: recipient, skill-id: skill-id }))
              ERR-ALREADY-ATTESTED)

    ;; Verify the skill is active
    (let ((skill-data (unwrap! (map-get? skills skill-id) ERR-SKILL-NOT-FOUND)))
      (asserts! (get active skill-data) ERR-SKILL-NOT-FOUND)

      ;; Create credential
      (map-set credentials credential-id {
        skill-id: skill-id,
        recipient: recipient,
        issued-at: stacks-block-height,
        status: STATUS-ACTIVE,
        attestation-count: u1
      })

      ;; Record the issuer's attestation
      (map-set attestations
        { credential-id: credential-id, attester: tx-sender }
        { attested-at: stacks-block-height }
      )

      ;; Create lookup entry
      (map-set recipient-skill-credential
        { recipient: recipient, skill-id: skill-id }
        credential-id
      )

      ;; Update recipient credential count
      (map-set recipient-credential-count recipient (+ current-count u1))

      (var-set next-credential-id (+ credential-id u1))
      (ok credential-id)
    )
  )
)

;; Add a peer attestation to an existing credential
(define-public (attest-credential (credential-id uint))
  (let
    (
      (cred (unwrap! (map-get? credentials credential-id) ERR-CREDENTIAL-NOT-FOUND))
    )
    ;; Validate
    (asserts! (is-active-issuer tx-sender) ERR-ISSUER-NOT-REGISTERED)
    (asserts! (not (is-eq tx-sender (get recipient cred))) ERR-SELF-ATTESTATION)
    (asserts! (is-eq (get status cred) STATUS-ACTIVE) ERR-CREDENTIAL-REVOKED)
    (asserts! (is-none (map-get? attestations { credential-id: credential-id, attester: tx-sender }))
              ERR-ALREADY-ATTESTED)

    ;; Record attestation
    (map-set attestations
      { credential-id: credential-id, attester: tx-sender }
      { attested-at: stacks-block-height }
    )

    ;; Update attestation count
    (map-set credentials credential-id
      (merge cred { attestation-count: (+ (get attestation-count cred) u1) })
    )

    (ok true)
  )
)

;; Revoke a credential (only the recipient can revoke their own credential)
(define-public (revoke-credential (credential-id uint))
  (let
    (
      (cred (unwrap! (map-get? credentials credential-id) ERR-CREDENTIAL-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get recipient cred)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status cred) STATUS-ACTIVE) ERR-CREDENTIAL-REVOKED)

    (map-set credentials credential-id
      (merge cred { status: STATUS-REVOKED })
    )
    (ok true)
  )
)

;; Deactivate a skill (only the creator can deactivate)
(define-public (deactivate-skill (skill-id uint))
  (let
    (
      (skill-data (unwrap! (map-get? skills skill-id) ERR-SKILL-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get creator skill-data)) ERR-NOT-AUTHORIZED)

    (map-set skills skill-id
      (merge skill-data { active: false })
    )
    (ok true)
  )
)

;; Deactivate an issuer (only contract owner or the issuer themselves)
(define-public (deactivate-issuer (issuer-address principal))
  (let
    (
      (issuer-data (unwrap! (map-get? issuers issuer-address) ERR-ISSUER-NOT-REGISTERED))
    )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) (is-eq tx-sender issuer-address))
              ERR-NOT-AUTHORIZED)

    (map-set issuers issuer-address
      (merge issuer-data { active: false })
    )
    (ok true)
  )
)

;; =====================
;; Read-Only Functions
;; =====================

;; Get issuer details
(define-read-only (get-issuer (who principal))
  (map-get? issuers who)
)

;; Get skill details
(define-read-only (get-skill (skill-id uint))
  (map-get? skills skill-id)
)

;; Get credential details
(define-read-only (get-credential (credential-id uint))
  (map-get? credentials credential-id)
)

;; Check if a specific principal attested a credential
(define-read-only (get-attestation (credential-id uint) (attester principal))
  (map-get? attestations { credential-id: credential-id, attester: attester })
)

;; Get credential ID for a recipient's skill
(define-read-only (get-credential-by-recipient-skill (recipient principal) (skill-id uint))
  (map-get? recipient-skill-credential { recipient: recipient, skill-id: skill-id })
)

;; Check if a credential has met the attestation threshold (is "verified")
(define-read-only (is-credential-verified (credential-id uint))
  (match (map-get? credentials credential-id)
    cred
      (match (map-get? skills (get skill-id cred))
        skill-data
          (and
            (is-eq (get status cred) STATUS-ACTIVE)
            (>= (get attestation-count cred) (get attestation-threshold skill-data))
          )
        false
      )
    false
  )
)

;; Check if an address is an active issuer
(define-read-only (is-registered-issuer (who principal))
  (is-active-issuer who)
)

;; Get the number of skills created by an issuer
(define-read-only (get-issuer-skill-count (who principal))
  (default-to u0 (map-get? issuer-skill-count who))
)

;; Get the number of credentials held by a recipient
(define-read-only (get-recipient-credential-count (who principal))
  (default-to u0 (map-get? recipient-credential-count who))
)

;; Get the next skill ID (useful for frontends)
(define-read-only (get-next-skill-id)
  (var-get next-skill-id)
)

;; Get the next credential ID (useful for frontends)
(define-read-only (get-next-credential-id)
  (var-get next-credential-id)
)
