;; OpenScore - Blockchain Transparency Index Smart Contract
;; A decentralized system for scoring government transparency and openness

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_SCORE (err u103))
(define-constant ERR_INVALID_ENTITY (err u104))
(define-constant ERR_ALREADY_VOTED (err u105))
(define-constant ERR_INSUFFICIENT_REPUTATION (err u106))

;; Score dimension weights (out of 100)
(define-constant WEIGHT_INFORMATION_ACCESS u25)
(define-constant WEIGHT_FINANCIAL_TRANSPARENCY u20)
(define-constant WEIGHT_DECISION_MAKING u15)
(define-constant WEIGHT_DATA_OPENNESS u15)
(define-constant WEIGHT_RESPONSE_TIME u15)
(define-constant WEIGHT_DIGITAL_PRESENCE u10)

;; Achievement thresholds
(define-constant TRANSPARENCY_CHAMPION_THRESHOLD u90)
(define-constant TRANSPARENCY_LEADER_THRESHOLD u75)
(define-constant TRANSPARENCY_COMMITTED_THRESHOLD u60)
(define-constant MIN_VOTING_REPUTATION u10)

;; Data structures
(define-map government-entities
  { entity-id: uint }
  {
    name: (string-ascii 100),
    entity-type: (string-ascii 50),
    jurisdiction: (string-ascii 50),
    contact-info: (string-ascii 200),
    registration-block: uint,
    is-verified: bool,
    is-active: bool
  }
)

(define-map transparency-reports
  { report-id: uint }
  {
    entity-id: uint,
    reporter: principal,
    information-access-score: uint,
    financial-transparency-score: uint,
    decision-making-score: uint,
    data-openness-score: uint,
    response-time-score: uint,
    digital-presence-score: uint,
    comments: (string-ascii 500),
    submission-block: uint,
    total-votes: uint,
    positive-votes: uint,
    is-validated: bool
  }
)

(define-map entity-scores
  { entity-id: uint }
  {
    current-score: uint,
    total-reports: uint,
    last-updated: uint,
    score-trend: int,
    information-access-avg: uint,
    financial-transparency-avg: uint,
    decision-making-avg: uint,
    data-openness-avg: uint,
    response-time-avg: uint,
    digital-presence-avg: uint
  }
)

(define-map vote-records
  { report-id: uint, voter: principal }
  { vote-weight: uint, vote-positive: bool, vote-block: uint }
)

(define-map voter-reputation
  { voter: principal }
  { reputation-score: uint, total-votes: uint, accurate-votes: uint }
)

(define-map entity-achievements
  { entity-id: uint, achievement-type: (string-ascii 50) }
  { awarded-block: uint, score-at-award: uint }
)

;; Counters
(define-data-var next-entity-id uint u1)
(define-data-var next-report-id uint u1)
(define-data-var total-entities uint u0)
(define-data-var total-reports uint u0)

;; Entity Management Functions
(define-public (register-entity (name (string-ascii 100)) 
                               (entity-type (string-ascii 50))
                               (jurisdiction (string-ascii 50))
                               (contact-info (string-ascii 200)))
  (let (
    (entity-id (var-get next-entity-id))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> (len name) u0) ERR_INVALID_ENTITY)
    
    (map-set government-entities
      { entity-id: entity-id }
      {
        name: name,
        entity-type: entity-type,
        jurisdiction: jurisdiction,
        contact-info: contact-info,
        registration-block: stacks-block-height,
        is-verified: false,
        is-active: true
      }
    )
    
    ;; Initialize entity score
    (map-set entity-scores
      { entity-id: entity-id }
      {
        current-score: u0,
        total-reports: u0,
        last-updated: stacks-block-height,
        score-trend: 0,
        information-access-avg: u0,
        financial-transparency-avg: u0,
        decision-making-avg: u0,
        data-openness-avg: u0,
        response-time-avg: u0,
        digital-presence-avg: u0
      }
    )
    
    (var-set next-entity-id (+ entity-id u1))
    (var-set total-entities (+ (var-get total-entities) u1))
    (ok entity-id)
  )
)

(define-public (verify-entity (entity-id uint))
  (let (
    (entity (unwrap! (map-get? government-entities { entity-id: entity-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set government-entities
      { entity-id: entity-id }
      (merge entity { is-verified: true })
    )
    (ok true)
  )
)

;; Report Submission Functions
(define-public (submit-report (entity-id uint)
                             (info-access uint)
                             (financial-trans uint)
                             (decision-making uint)
                             (data-open uint)
                             (response-time uint)
                             (digital-presence uint)
                             (comments (string-ascii 500)))
  (let (
    (report-id (var-get next-report-id))
    (entity (unwrap! (map-get? government-entities { entity-id: entity-id }) ERR_NOT_FOUND))
  )
    ;; Validate scores are within 0-100 range
    (asserts! (and (<= info-access u100) (<= financial-trans u100) 
                  (<= decision-making u100) (<= data-open u100)
                  (<= response-time u100) (<= digital-presence u100)) ERR_INVALID_SCORE)
    (asserts! (get is-active entity) ERR_INVALID_ENTITY)
    
    (map-set transparency-reports
      { report-id: report-id }
      {
        entity-id: entity-id,
        reporter: tx-sender,
        information-access-score: info-access,
        financial-transparency-score: financial-trans,
        decision-making-score: decision-making,
        data-openness-score: data-open,
        response-time-score: response-time,
        digital-presence-score: digital-presence,
        comments: comments,
        submission-block: stacks-block-height,
        total-votes: u0,
        positive-votes: u0,
        is-validated: false
      }
    )
    
    ;; Initialize voter reputation if not exists
    (if (is-none (map-get? voter-reputation { voter: tx-sender }))
      (map-set voter-reputation
        { voter: tx-sender }
        { reputation-score: u50, total-votes: u0, accurate-votes: u0 }
      )
      true
    )
    
    (var-set next-report-id (+ report-id u1))
    (var-set total-reports (+ (var-get total-reports) u1))
    (ok report-id)
  )
)

;; Voting Functions
(define-public (vote-on-report (report-id uint) (vote-positive bool))
  (let (
    (report (unwrap! (map-get? transparency-reports { report-id: report-id }) ERR_NOT_FOUND))
    (voter-rep (default-to { reputation-score: u0, total-votes: u0, accurate-votes: u0 }
                          (map-get? voter-reputation { voter: tx-sender })))
    (vote-weight (get reputation-score voter-rep))
  )
    ;; Check if already voted
    (asserts! (is-none (map-get? vote-records { report-id: report-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    (asserts! (>= vote-weight MIN_VOTING_REPUTATION) ERR_INSUFFICIENT_REPUTATION)
    (asserts! (not (is-eq tx-sender (get reporter report))) ERR_UNAUTHORIZED)
    
    ;; Record vote
    (map-set vote-records
      { report-id: report-id, voter: tx-sender }
      { vote-weight: vote-weight, vote-positive: vote-positive, vote-block: stacks-block-height }
    )
    
    ;; Update report vote counts
    (map-set transparency-reports
      { report-id: report-id }
      (merge report {
        total-votes: (+ (get total-votes report) vote-weight),
        positive-votes: (if vote-positive 
                          (+ (get positive-votes report) vote-weight)
                          (get positive-votes report))
      })
    )
    
    ;; Update voter reputation
    (map-set voter-reputation
      { voter: tx-sender }
      (merge voter-rep { total-votes: (+ (get total-votes voter-rep) u1) })
    )
    
    (ok true)
  )
)

;; Score Calculation Functions
(define-public (calculate-final-score (entity-id uint))
  (let (
    (entity (unwrap! (map-get? government-entities { entity-id: entity-id }) ERR_NOT_FOUND))
    (current-scores (unwrap! (map-get? entity-scores { entity-id: entity-id }) ERR_NOT_FOUND))
    (validated-reports (get-validated-reports entity-id))
  )
    (asserts! (> (len validated-reports) u0) ERR_NOT_FOUND)
    
    (let (
      (avg-scores (calculate-average-scores validated-reports))
      (weighted-score (calculate-weighted-score avg-scores))
      (previous-score (get current-score current-scores))
      (score-trend (if (> weighted-score previous-score) 1 
                     (if (< weighted-score previous-score) -1 0)))
    )
      (begin
        (map-set entity-scores
          { entity-id: entity-id }
          {
            current-score: weighted-score,
            total-reports: (get total-reports current-scores),
            last-updated: stacks-block-height,
            score-trend: score-trend,
            information-access-avg: (get information-access avg-scores),
            financial-transparency-avg: (get financial-transparency avg-scores),
            decision-making-avg: (get decision-making avg-scores),
            data-openness-avg: (get data-openness avg-scores),
            response-time-avg: (get response-time avg-scores),
            digital-presence-avg: (get digital-presence avg-scores)
          }
        )
        
        ;; Check for achievements
        (unwrap! (check-and-award-achievements entity-id weighted-score) (err u999))
        
        (ok weighted-score)
      )
    )
  )
)

;; Achievement System
(define-public (award-achievement (entity-id uint) (achievement-type (string-ascii 50)))
  (let (
    (entity (unwrap! (map-get? government-entities { entity-id: entity-id }) ERR_NOT_FOUND))
    (scores (unwrap! (map-get? entity-scores { entity-id: entity-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (map-set entity-achievements
      { entity-id: entity-id, achievement-type: achievement-type }
      { awarded-block: stacks-block-height, score-at-award: (get current-score scores) }
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-entity-info (entity-id uint))
  (map-get? government-entities { entity-id: entity-id })
)

(define-read-only (get-entity-score (entity-id uint))
  (map-get? entity-scores { entity-id: entity-id })
)

(define-read-only (get-report-info (report-id uint))
  (map-get? transparency-reports { report-id: report-id })
)

(define-read-only (get-voter-reputation (voter principal))
  (map-get? voter-reputation { voter: voter })
)

(define-read-only (get-vote-record (report-id uint) (voter principal))
  (map-get? vote-records { report-id: report-id, voter: voter })
)

(define-read-only (get-achievement (entity-id uint) (achievement-type (string-ascii 50)))
  (map-get? entity-achievements { entity-id: entity-id, achievement-type: achievement-type })
)

(define-read-only (get-total-entities)
  (var-get total-entities)
)

(define-read-only (get-total-reports)
  (var-get total-reports)
)

;; Helper functions
(define-private (get-validated-reports (entity-id uint))
  ;; This would iterate through reports and return validated ones
  ;; For simplicity, returning empty list - in full implementation would filter reports
  (list)
)

(define-private (calculate-average-scores (reports (list 100 uint)))
  ;; Simplified - would calculate averages from report list
  {
    information-access: u0,
    financial-transparency: u0,
    decision-making: u0,
    data-openness: u0,
    response-time: u0,
    digital-presence: u0
  }
)

(define-private (calculate-weighted-score (avg-scores { information-access: uint, financial-transparency: uint, decision-making: uint, data-openness: uint, response-time: uint, digital-presence: uint }))
  (/
    (+
      (* (get information-access avg-scores) WEIGHT_INFORMATION_ACCESS)
      (* (get financial-transparency avg-scores) WEIGHT_FINANCIAL_TRANSPARENCY)
      (* (get decision-making avg-scores) WEIGHT_DECISION_MAKING)
      (* (get data-openness avg-scores) WEIGHT_DATA_OPENNESS)
      (* (get response-time avg-scores) WEIGHT_RESPONSE_TIME)
      (* (get digital-presence avg-scores) WEIGHT_DIGITAL_PRESENCE)
    )
    u100
  )
)

(define-private (check-and-award-achievements (entity-id uint) (score uint))
  (begin
    (if (>= score TRANSPARENCY_CHAMPION_THRESHOLD)
      (map-set entity-achievements
        { entity-id: entity-id, achievement-type: "transparency-champion" }
        { awarded-block: stacks-block-height, score-at-award: score }
      )
      true
    )
    
    (if (>= score TRANSPARENCY_LEADER_THRESHOLD)
      (map-set entity-achievements
        { entity-id: entity-id, achievement-type: "transparency-leader" }
        { awarded-block: stacks-block-height, score-at-award: score }
      )
      true
    )
    
    (if (>= score TRANSPARENCY_COMMITTED_THRESHOLD)
      (map-set entity-achievements
        { entity-id: entity-id, achievement-type: "transparency-committed" }
        { awarded-block: stacks-block-height, score-at-award: score }
      )
      true
    )
    
    (ok true)
  )
)

;; title: openscore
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

