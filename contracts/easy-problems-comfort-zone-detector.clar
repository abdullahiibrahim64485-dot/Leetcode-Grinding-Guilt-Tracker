;; title: easy-problems-comfort-zone-detector
;; version: 1.0.0
;; summary: Tracks coding problem difficulty patterns to detect comfort zone habits
;; description: This contract monitors your problem-solving journey, identifying when you're
;;              stuck in the easy problems comfort zone and avoiding harder challenges.
;;              It provides metrics, statistics, and warnings to help improve your practice diversity.

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-DIFFICULTY (err u101))
(define-constant ERR-PROBLEM-ALREADY-RECORDED (err u102))
(define-constant ERR-USER-NOT-FOUND (err u103))
(define-constant ERR-NO-PROBLEMS-SOLVED (err u104))

;; Difficulty levels: 1 = Easy, 2 = Medium, 3 = Hard
(define-constant DIFFICULTY-EASY u1)
(define-constant DIFFICULTY-MEDIUM u2)
(define-constant DIFFICULTY-HARD u3)

;; Comfort zone thresholds
(define-constant COMFORT-ZONE-THRESHOLD u80) ;; 80% easy problems = comfort zone
(define-constant WARNING-THRESHOLD u90) ;; 90% easy problems = severe comfort zone

;; data vars
(define-data-var total-problems-tracked uint u0)
(define-data-var total-users uint u0)

;; data maps
;; Track individual problems solved by users
(define-map user-problems
  { user: principal, problem-name: (string-ascii 100) }
  {
    difficulty: uint,
    solved-at-block: uint,
    timestamp: uint
  }
)

;; Track user statistics
(define-map user-stats
  { user: principal }
  {
    total-problems: uint,
    easy-count: uint,
    medium-count: uint,
    hard-count: uint,
    comfort-zone-score: uint,
    last-solved-block: uint,
    streak-days: uint
  }
)

;; Track problem metadata
(define-map problem-registry
  { problem-name: (string-ascii 100) }
  {
    difficulty: uint,
    times-solved: uint,
    first-solver: principal
  }
)

;; Track daily activity for streak calculation
(define-map user-daily-activity
  { user: principal, day: uint }
  { problems-solved: uint }
)

;; public functions

;; Record a solved problem with difficulty level
(define-public (record-problem-solved (problem-name (string-ascii 100)) (difficulty uint))
  (let
    (
      (caller tx-sender)
      (current-block stacks-block-height)
      (problem-key { user: caller, problem-name: problem-name })
    )
    ;; Validate difficulty
    (asserts! (or (is-eq difficulty DIFFICULTY-EASY)
                  (is-eq difficulty DIFFICULTY-MEDIUM)
                  (is-eq difficulty DIFFICULTY-HARD))
              ERR-INVALID-DIFFICULTY)
    
    ;; Check if problem already recorded by this user
    (asserts! (is-none (map-get? user-problems problem-key))
              ERR-PROBLEM-ALREADY-RECORDED)
    
    ;; Record the problem
    (map-set user-problems
      problem-key
      {
        difficulty: difficulty,
        solved-at-block: current-block,
        timestamp: burn-block-height
      }
    )
    
    ;; Update user stats
    (update-user-statistics caller difficulty current-block)
    
    ;; Update problem registry
    (update-problem-registry problem-name difficulty caller)
    
    ;; Increment total problems tracked
    (var-set total-problems-tracked (+ (var-get total-problems-tracked) u1))
    
    (ok true)
  )
)

;; Update user statistics after solving a problem
(define-private (update-user-statistics (user principal) (difficulty uint) (current-block uint))
  (let
    (
      (existing-stats (default-to
        {
          total-problems: u0,
          easy-count: u0,
          medium-count: u0,
          hard-count: u0,
          comfort-zone-score: u0,
          last-solved-block: u0,
          streak-days: u0
        }
        (map-get? user-stats { user: user })
      ))
      (new-total (+ (get total-problems existing-stats) u1))
      (new-easy (if (is-eq difficulty DIFFICULTY-EASY)
                    (+ (get easy-count existing-stats) u1)
                    (get easy-count existing-stats)))
      (new-medium (if (is-eq difficulty DIFFICULTY-MEDIUM)
                      (+ (get medium-count existing-stats) u1)
                      (get medium-count existing-stats)))
      (new-hard (if (is-eq difficulty DIFFICULTY-HARD)
                    (+ (get hard-count existing-stats) u1)
                    (get hard-count existing-stats)))
    )
    ;; Calculate comfort zone score (percentage of easy problems)
    (let
      (
        (comfort-score (/ (* new-easy u100) new-total))
      )
      (map-set user-stats
        { user: user }
        {
          total-problems: new-total,
          easy-count: new-easy,
          medium-count: new-medium,
          hard-count: new-hard,
          comfort-zone-score: comfort-score,
          last-solved-block: current-block,
          streak-days: (get streak-days existing-stats)
        }
      )
      
      ;; Increment total users if this is their first problem
      (if (is-eq (get total-problems existing-stats) u0)
        (var-set total-users (+ (var-get total-users) u1))
        true
      )
    )
  )
)

;; Update problem registry
(define-private (update-problem-registry (problem-name (string-ascii 100)) (difficulty uint) (solver principal))
  (let
    (
      (existing-problem (map-get? problem-registry { problem-name: problem-name }))
    )
    (match existing-problem
      problem-data
      (map-set problem-registry
        { problem-name: problem-name }
        {
          difficulty: (get difficulty problem-data),
          times-solved: (+ (get times-solved problem-data) u1),
          first-solver: (get first-solver problem-data)
        }
      )
      (map-set problem-registry
        { problem-name: problem-name }
        {
          difficulty: difficulty,
          times-solved: u1,
          first-solver: solver
        }
      )
    )
  )
)

;; read only functions

;; Get comfort zone score for a user
(define-read-only (get-comfort-zone-score (user principal))
  (ok (get comfort-zone-score
    (default-to
      {
        total-problems: u0,
        easy-count: u0,
        medium-count: u0,
        hard-count: u0,
        comfort-zone-score: u0,
        last-solved-block: u0,
        streak-days: u0
      }
      (map-get? user-stats { user: user })
    )
  ))
)

;; Check if user is in comfort zone
(define-read-only (is-in-comfort-zone (user principal))
  (let
    (
      (stats (map-get? user-stats { user: user }))
    )
    (match stats
      user-data
      (ok (>= (get comfort-zone-score user-data) COMFORT-ZONE-THRESHOLD))
      ERR-USER-NOT-FOUND
    )
  )
)

;; Get difficulty distribution for a user
(define-read-only (check-difficulty-distribution (user principal))
  (let
    (
      (stats (map-get? user-stats { user: user }))
    )
    (match stats
      user-data
      (ok {
        total: (get total-problems user-data),
        easy: (get easy-count user-data),
        medium: (get medium-count user-data),
        hard: (get hard-count user-data),
        comfort-zone-score: (get comfort-zone-score user-data)
      })
      ERR-USER-NOT-FOUND
    )
  )
)

;; Get total problems by difficulty level for a user
(define-read-only (get-total-problems-by-difficulty (user principal) (difficulty uint))
  (let
    (
      (stats (map-get? user-stats { user: user }))
    )
    (match stats
      user-data
      (ok (if (is-eq difficulty DIFFICULTY-EASY)
              (get easy-count user-data)
              (if (is-eq difficulty DIFFICULTY-MEDIUM)
                  (get medium-count user-data)
                  (if (is-eq difficulty DIFFICULTY-HARD)
                      (get hard-count user-data)
                      u0))))
      ERR-USER-NOT-FOUND
    )
  )
)

;; Get problem details
(define-read-only (get-problem-details (problem-name (string-ascii 100)))
  (ok (map-get? problem-registry { problem-name: problem-name }))
)

;; Get user problem record
(define-read-only (get-user-problem-record (user principal) (problem-name (string-ascii 100)))
  (ok (map-get? user-problems { user: user, problem-name: problem-name }))
)

;; Get all user stats
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats { user: user }))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-problems-tracked: (var-get total-problems-tracked),
    total-users: (var-get total-users)
  })
)

;; Get comfort zone warning level (0 = good diversity, 1 = comfort zone, 2 = severe comfort zone)
(define-read-only (get-comfort-zone-warning-level (user principal))
  (let
    (
      (stats (map-get? user-stats { user: user }))
    )
    (match stats
      user-data
      (let
        ((score (get comfort-zone-score user-data)))
        (ok (if (>= score WARNING-THRESHOLD)
                u2
                (if (>= score COMFORT-ZONE-THRESHOLD)
                    u1
                    u0)))
      )
      ERR-USER-NOT-FOUND
    )
  )
)

