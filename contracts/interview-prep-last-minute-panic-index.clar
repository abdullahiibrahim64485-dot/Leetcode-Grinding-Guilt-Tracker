;; title: interview-prep-last-minute-panic-index
;; version: 1.0.0
;; summary: Measures interview preparation patterns and calculates panic index
;; description: This contract tracks your interview dates and daily practice activity,
;;              calculating a "panic index" based on sudden activity spikes 48 hours before
;;              scheduled interviews compared to your 6-month baseline activity.

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-DATE (err u201))
(define-constant ERR-INTERVIEW-NOT-FOUND (err u202))
(define-constant ERR-USER-NOT-FOUND (err u203))
(define-constant ERR-INVALID-ACTIVITY (err u204))
(define-constant ERR-NO-ACTIVITY-RECORDED (err u205))

;; Time constants (in blocks, ~10 min per block)
(define-constant BLOCKS-PER-DAY u144)
(define-constant BLOCKS-PER-HOUR u6)
(define-constant PANIC-WINDOW-BLOCKS u288) ;; 48 hours
(define-constant BASELINE-WINDOW-BLOCKS u25920) ;; ~6 months

;; Panic index thresholds
(define-constant LOW-PANIC-THRESHOLD u30)
(define-constant MEDIUM-PANIC-THRESHOLD u60)
(define-constant HIGH-PANIC-THRESHOLD u85)

;; data vars
(define-data-var total-interviews-scheduled uint u0)
(define-data-var total-panic-episodes uint u0)

;; data maps

;; Track scheduled interviews
(define-map user-interviews
  { user: principal, interview-id: uint }
  {
    scheduled-block: uint,
    scheduled-timestamp: uint,
    company-name: (string-ascii 50),
    is-completed: bool,
    panic-index: uint,
    problems-solved-before: uint
  }
)

;; Track user interview counter
(define-map user-interview-count
  { user: principal }
  { count: uint }
)

;; Track daily activity
(define-map daily-activity
  { user: principal, day-block: uint }
  {
    problems-solved: uint,
    hours-studied: uint,
    topics-covered: uint
  }
)

;; Track user activity summary
(define-map user-activity-summary
  { user: principal }
  {
    total-days-active: uint,
    total-problems-solved: uint,
    average-daily-problems: uint,
    last-activity-block: uint,
    highest-panic-index: uint
  }
)

;; Track panic episodes (when panic index > 85)
(define-map panic-episodes
  { user: principal, episode-id: uint }
  {
    interview-id: uint,
    panic-index: uint,
    spike-magnitude: uint,
    occurred-at-block: uint
  }
)

;; Track user panic episode counter
(define-map user-panic-count
  { user: principal }
  { count: uint }
)

;; public functions

;; Schedule an interview
(define-public (schedule-interview (scheduled-block uint) (company-name (string-ascii 50)))
  (let
    (
      (caller tx-sender)
      (current-block stacks-block-height)
      (interview-count (default-to { count: u0 } (map-get? user-interview-count { user: caller })))
      (next-id (+ (get count interview-count) u1))
    )
    ;; Validate scheduled block is in the future
    (asserts! (> scheduled-block current-block) ERR-INVALID-DATE)
    
    ;; Create interview record
    (map-set user-interviews
      { user: caller, interview-id: next-id }
      {
        scheduled-block: scheduled-block,
        scheduled-timestamp: burn-block-height,
        company-name: company-name,
        is-completed: false,
        panic-index: u0,
        problems-solved-before: u0
      }
    )
    
    ;; Update interview count
    (map-set user-interview-count
      { user: caller }
      { count: next-id }
    )
    
    ;; Increment global counter
    (var-set total-interviews-scheduled (+ (var-get total-interviews-scheduled) u1))
    
    (ok next-id)
  )
)

;; Record daily activity
(define-public (record-daily-activity (problems-solved uint) (hours-studied uint) (topics-covered uint))
  (let
    (
      (caller tx-sender)
      (current-block stacks-block-height)
      (day-block (/ current-block BLOCKS-PER-DAY))
    )
    ;; Validate inputs
    (asserts! (> problems-solved u0) ERR-INVALID-ACTIVITY)
    
    ;; Record daily activity
    (map-set daily-activity
      { user: caller, day-block: day-block }
      {
        problems-solved: problems-solved,
        hours-studied: hours-studied,
        topics-covered: topics-covered
      }
    )
    
    ;; Update user activity summary
    (update-activity-summary caller problems-solved current-block)
    
    (ok true)
  )
)

;; Update user activity summary
(define-private (update-activity-summary (user principal) (problems-solved uint) (current-block uint))
  (let
    (
      (existing-summary (default-to
        {
          total-days-active: u0,
          total-problems-solved: u0,
          average-daily-problems: u0,
          last-activity-block: u0,
          highest-panic-index: u0
        }
        (map-get? user-activity-summary { user: user })
      ))
      (new-total-days (+ (get total-days-active existing-summary) u1))
      (new-total-problems (+ (get total-problems-solved existing-summary) problems-solved))
    )
    (let
      (
        (new-average (/ new-total-problems new-total-days))
      )
      (map-set user-activity-summary
        { user: user }
        {
          total-days-active: new-total-days,
          total-problems-solved: new-total-problems,
          average-daily-problems: new-average,
          last-activity-block: current-block,
          highest-panic-index: (get highest-panic-index existing-summary)
        }
      )
    )
  )
)

;; Calculate panic index for upcoming interview
(define-public (calculate-panic-index (interview-id uint))
  (let
    (
      (caller tx-sender)
      (interview-data (unwrap! (map-get? user-interviews { user: caller, interview-id: interview-id })
                                ERR-INTERVIEW-NOT-FOUND))
      (current-block stacks-block-height)
      (interview-block (get scheduled-block interview-data))
    )
    ;; Calculate blocks until interview
    (let
      (
        (blocks-until-interview (if (> interview-block current-block)
                                    (- interview-block current-block)
                                    u0))
        (is-in-panic-window (<= blocks-until-interview PANIC-WINDOW-BLOCKS))
      )
      (if is-in-panic-window
        ;; Calculate panic based on recent activity vs baseline
        (let
          (
            (recent-activity (get-recent-activity-count caller PANIC-WINDOW-BLOCKS current-block))
            (baseline-activity (get-baseline-activity-average caller))
            (panic-score (calculate-panic-score recent-activity baseline-activity))
          )
          ;; Update interview record with panic index
          (map-set user-interviews
            { user: caller, interview-id: interview-id }
            (merge interview-data { panic-index: panic-score, problems-solved-before: recent-activity })
          )
          
          ;; Record panic episode if threshold exceeded
          (if (>= panic-score HIGH-PANIC-THRESHOLD)
            (record-panic-episode caller interview-id panic-score current-block)
            true
          )
          
          ;; Update highest panic index if needed
          (update-highest-panic-index caller panic-score)
          
          (ok panic-score)
        )
        (ok u0) ;; Not in panic window yet
      )
    )
  )
)

;; Calculate panic score based on activity comparison
(define-private (calculate-panic-score (recent-activity uint) (baseline-average uint))
  (if (is-eq baseline-average u0)
    ;; If no baseline, use recent activity as indicator
    (if (> recent-activity u20) u90 u50)
    ;; Calculate spike magnitude
    (let
      (
        (activity-ratio (/ (* recent-activity u100) baseline-average))
      )
      ;; Map ratio to panic index (0-100)
      (if (>= activity-ratio u500) u100  ;; 5x baseline = max panic
          (if (>= activity-ratio u300) u90
              (if (>= activity-ratio u200) u75
                  (if (>= activity-ratio u150) u60
                      (if (>= activity-ratio u100) u40
                          u20)))))
    )
  )
)

;; Get recent activity count
(define-private (get-recent-activity-count (user principal) (blocks-back uint) (current-block uint))
  (let
    (
      (start-block (if (> current-block blocks-back) (- current-block blocks-back) u0))
      (start-day (/ start-block BLOCKS-PER-DAY))
      (current-day (/ current-block BLOCKS-PER-DAY))
    )
    ;; Sum activity from recent days (simplified - would iterate in production)
    (fold + (list
      (get-daily-problems user current-day)
      (get-daily-problems user (- current-day u1))
      (get-daily-problems user (- current-day u2))
    ) u0)
  )
)

;; Get problems solved on a specific day
(define-private (get-daily-problems (user principal) (day-block uint))
  (let
    (
      (activity-data (map-get? daily-activity { user: user, day-block: day-block }))
    )
    (match activity-data
      data (get problems-solved data)
      u0
    )
  )
)

;; Get baseline activity average
(define-private (get-baseline-activity-average (user principal))
  (let
    (
      (summary-data (map-get? user-activity-summary { user: user }))
    )
    (match summary-data
      data (get average-daily-problems data)
      u0
    )
  )
)

;; Record a panic episode
(define-private (record-panic-episode (user principal) (interview-id uint) (panic-score uint) (current-block uint))
  (let
    (
      (panic-count (default-to { count: u0 } (map-get? user-panic-count { user: user })))
      (next-episode-id (+ (get count panic-count) u1))
    )
    (map-set panic-episodes
      { user: user, episode-id: next-episode-id }
      {
        interview-id: interview-id,
        panic-index: panic-score,
        spike-magnitude: panic-score,
        occurred-at-block: current-block
      }
    )
    
    (map-set user-panic-count
      { user: user }
      { count: next-episode-id }
    )
    
    (var-set total-panic-episodes (+ (var-get total-panic-episodes) u1))
  )
)

;; Update highest panic index
(define-private (update-highest-panic-index (user principal) (new-panic-index uint))
  (let
    (
      (summary (map-get? user-activity-summary { user: user }))
    )
    (match summary
      existing-data
      (if (> new-panic-index (get highest-panic-index existing-data))
        (map-set user-activity-summary
          { user: user }
          (merge existing-data { highest-panic-index: new-panic-index })
        )
        true
      )
      true
    )
  )
)

;; Mark interview as completed
(define-public (mark-interview-completed (interview-id uint))
  (let
    (
      (caller tx-sender)
      (interview-data (unwrap! (map-get? user-interviews { user: caller, interview-id: interview-id })
                                ERR-INTERVIEW-NOT-FOUND))
    )
    (map-set user-interviews
      { user: caller, interview-id: interview-id }
      (merge interview-data { is-completed: true })
    )
    (ok true)
  )
)

;; read only functions

;; Get interview details
(define-read-only (get-interview-details (user principal) (interview-id uint))
  (ok (map-get? user-interviews { user: user, interview-id: interview-id }))
)

;; Get user's interview count
(define-read-only (get-user-interview-count (user principal))
  (ok (default-to { count: u0 } (map-get? user-interview-count { user: user })))
)

;; Get activity comparison
(define-read-only (get-activity-comparison (user principal))
  (let
    (
      (summary (map-get? user-activity-summary { user: user }))
    )
    (match summary
      user-data
      (ok {
        baseline-average: (get average-daily-problems user-data),
        total-problems: (get total-problems-solved user-data),
        highest-panic-index: (get highest-panic-index user-data),
        days-active: (get total-days-active user-data)
      })
      ERR-USER-NOT-FOUND
    )
  )
)

;; Get panic episode details
(define-read-only (get-panic-episode (user principal) (episode-id uint))
  (ok (map-get? panic-episodes { user: user, episode-id: episode-id }))
)

;; Get user's total panic episodes
(define-read-only (get-user-panic-count (user principal))
  (ok (default-to { count: u0 } (map-get? user-panic-count { user: user })))
)

;; Get daily activity for specific day
(define-read-only (get-daily-activity-details (user principal) (day-block uint))
  (ok (map-get? daily-activity { user: user, day-block: day-block }))
)

;; Get user activity summary
(define-read-only (get-user-activity-summary (user principal))
  (ok (map-get? user-activity-summary { user: user }))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-interviews-scheduled: (var-get total-interviews-scheduled),
    total-panic-episodes: (var-get total-panic-episodes)
  })
)

;; Get panic level description (0 = calm, 1 = low, 2 = medium, 3 = high, 4 = extreme)
(define-read-only (get-panic-level (panic-index uint))
  (ok (if (>= panic-index HIGH-PANIC-THRESHOLD)
          u4
          (if (>= panic-index MEDIUM-PANIC-THRESHOLD)
              u3
              (if (>= panic-index LOW-PANIC-THRESHOLD)
                  u2
                  (if (> panic-index u0)
                      u1
                      u0)))))
)

