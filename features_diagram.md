# CoSci Feature Diagrams

Mermaid code for the CoSci flowcharts, use case diagrams, ERD, and database
schema. Copy each code
block (without the ```` ```mermaid ```` fence) into the Mermaid Live Editor
(https://mermaid.live) to render it.

Mermaid has no dedicated use case diagram type, so the use case diagrams are
drawn as flowcharts: actors are on the left and each use case is a rounded
(stadium) shape inside the system boundary.

---

## 1. System Flowchart: Access and Role Routing

How a user gets from opening the app to the correct workspace.

```mermaid
flowchart TD
    A([Start: Open CoSci]) --> B[Initialize Firebase and app services]
    B --> C{Signed-in session?}
    C -- No --> D[Get Started screen]
    D --> E{Has an account?}
    E -- No --> F[Create Account<br/>name, program, year level,<br/>psu.edu.ph email, password]
    F --> G[Send verification email]
    E -- Yes --> H[Sign In]
    H --> I{Correct email<br/>and password?}
    I -- No --> J[Show error / Forgot Password] --> H
    I -- Yes --> C2{Account suspended<br/>or archived?}
    C -- Yes --> C2
    C2 -- Yes --> K([Access blocked])
    C2 -- No --> L{Role?}
    L -- Admin --> M([Admin Dashboard])
    L -- Instructor --> N([Instructor Dashboard])
    L -- Student --> O{Email verified?}
    G --> O
    O -- No --> P[Email Verification screen<br/>resend / refresh] --> O
    O -- Yes --> Q{Student ID verified?}
    Q -- No --> R[Student ID Verification<br/>photo, OCR, review details]
    R --> S{PSU CCS student,<br/>name matches,<br/>ID not used?}
    S -- No --> T[Rejected / needs review] --> R
    S -- Yes --> U([Student Dashboard])
    Q -- Yes --> U
```

---

## 2. Flowchart: Student Lessons (language first)

Pressing **Lessons** first shows the programming-language choices. No lesson is
shown until a language is picked.

```mermaid
flowchart TD
    A([Student taps Lessons]) --> B[Load published lessons<br/>for program and year level]
    B --> C{1st Year student?}
    C -- Yes --> D[Show language choice:<br/>C++ only]
    C -- No --> E[Show language choices:<br/>C++, Java, JavaScript]
    D --> F{Student picks a language}
    E --> F
    F -- Language has no lessons --> G[Card disabled:<br/>No lessons yet] --> F
    F -- Language picked --> H[Show only that language's lessons<br/>Lesson 1, Lesson 2, Lesson 3 ...]
    H --> I[Show progress bar and<br/>Recommended next lesson]
    I --> J{Student taps a lesson}
    J -- Locked --> K[Message: complete the<br/>previous lesson first] --> J
    J -- Unlocked or completed --> L[Lesson Detail<br/>overview, objectives, steps,<br/>examples, code]
    L --> M[Mark lesson complete]
    M --> N[Save progress, XP, streak]
    N --> O[Next lesson in this<br/>language unlocks]
    O --> H
    H -- Change language / Back --> F
```

---

## 3. Flowchart: Student Learning Activities

```mermaid
flowchart TD
    A([Student Dashboard]) --> B{Choose activity}
    B --> L[Lessons<br/>see Flowchart 2]
    B --> S[Code Simulation]
    B --> Q[Quizzes]
    B --> P[Puzzles]
    B --> G[Gamification and Achievements]
    B --> R[Progress Tracking]

    S --> SL[Choose programming language first<br/>C++, Java, JavaScript<br/>1st Year: C++ only]
    Q --> QL[Choose programming language first]
    P --> PL[Choose programming language first]
    SL --> S1[Pick a task of that language]
    S1 --> S2[Edit code, add input]
    S2 --> S3[Run on hosted compiler]
    S3 --> S4{Compiles and<br/>runs?}
    S4 -- No --> S5[Error card: mistake, line,<br/>what went wrong, how to fix] --> S2
    S4 -- Yes --> S6[Submit: check public<br/>and protected test cases]
    S6 --> S7{All tests pass?}
    S7 -- No --> S2
    S7 -- Yes --> X[Record attempt, XP, badges]

    QL --> Q1{Quiz unlocked?}
    Q1 -- No --> Q2[Pass or use up attempts<br/>on the previous quiz] --> QL
    Q1 -- Yes --> Q3[Answer questions]
    Q3 --> Q4[Trusted evaluator grades]
    Q4 --> Q5[Show score and explanations] --> X

    PL --> P1{Puzzle unlocked?}
    P1 -- No --> P2[Solve the previous puzzle] --> PL
    P1 -- Yes --> P3[Arrange or select code pieces]
    P3 --> P4{Correct?}
    P4 -- No --> P5[Feedback on what is wrong<br/>plus hint, answer hidden] --> P3
    P4 -- Yes --> X

    X --> R
    G --> G1[View XP, level, rank,<br/>streak, badges]
    G1 --> G2[Download PDF certificate]
    R --> R1[Progress by programming language]
```

---

## 4. Flowchart: Content Creation and Instructor Approval

Lessons and quizzes uploaded by the admin need an instructor's approval before
they can be published to students.

```mermaid
flowchart TD
    A([Admin]) --> B{How is content made?}
    B -- Manually --> C[Create lesson or quiz]
    B -- From syllabus --> D[Upload or paste syllabus]
    D --> E[Extract units, topics,<br/>learning outcomes]
    E --> F[Generate draft lessons,<br/>quizzes, puzzles, simulations]
    F --> C2[Admin reviews and edits draft]
    C --> C2
    C2 --> V[Compile and validate<br/>code examples]
    V --> H[Send for instructor review<br/>status: Pending]
    H --> I([Instructor: Content Approvals])
    I --> J[Review full content,<br/>quiz answer keys, checklist]
    J --> K{Decision}
    K -- Request changes --> L[Status: Changes requested<br/>with note] --> C2
    K -- Approve --> M[Status: Approved]
    M --> N[Admin publishes]
    N --> O([Visible to students])
    O -. Admin edits approved content .-> H
```

---

## 5. Use Case Diagram: Whole System

```mermaid
flowchart LR
    Student(["👤 Student"])
    Instructor(["👤 Instructor"])
    Admin(["👤 Administrator"])
    Compiler(["⚙️ Hosted Compiler Service"])
    Firebase(["⚙️ Firebase Auth and Firestore"])

    subgraph CoSci["CoSci Gamified Learning System"]
        direction TB
        UC1([Register account])
        UC2([Sign in / Sign out])
        UC3([Verify email])
        UC4([Verify Student ID])
        UC5([Reset password])
        UC6([Manage account and security])

        UC7([Choose programming language])
        UC8([Read lessons])
        UC9([Run and submit code simulation])
        UC10([Take quizzes])
        UC11([Solve puzzles])
        UC12([View achievements and badges])
        UC13([Download certificate])
        UC14([Track progress])

        UC15([Approve or reject lessons and quizzes])
        UC16([Monitor students])
        UC17([View class analytics])
        UC18([Preview content])

        UC19([Manage users and roles])
        UC20([Manage lessons, quizzes,<br/>puzzles, simulations])
        UC21([Generate content from syllabus])
        UC22([Manage gamification and challenges])
        UC23([Post announcements])
        UC24([View reports and student analytics])
        UC25([Configure settings])
        UC26([View activity logs])
    end

    Student --- UC1
    Student --- UC2
    Student --- UC3
    Student --- UC4
    Student --- UC5
    Student --- UC6
    Student --- UC7
    Student --- UC8
    Student --- UC9
    Student --- UC10
    Student --- UC11
    Student --- UC12
    Student --- UC13
    Student --- UC14

    Instructor --- UC2
    Instructor --- UC6
    Instructor --- UC15
    Instructor --- UC16
    Instructor --- UC17
    Instructor --- UC18

    Admin --- UC2
    Admin --- UC6
    Admin --- UC19
    Admin --- UC20
    Admin --- UC21
    Admin --- UC22
    Admin --- UC23
    Admin --- UC24
    Admin --- UC25
    Admin --- UC26

    UC9 --- Compiler
    UC20 --- Compiler
    UC2 --- Firebase
    UC1 --- Firebase

    UC8 -. include .-> UC7
    UC13 -. extend .-> UC12
```

---

## 6. Use Case Diagram: Student

```mermaid
flowchart LR
    Student(["👤 Student"])
    Compiler(["⚙️ Hosted Compiler Service"])

    subgraph Student_Features["CoSci: Student"]
        direction TB
        S1([Register and sign in])
        S2([Verify email])
        S3([Verify Student ID with OCR])
        S4([View dashboard])
        S5([Choose programming language<br/>C++, Java, JavaScript])
        S6([Open lessons of chosen language])
        S7([Read lesson detail])
        S8([Run code simulation])
        S9([View error diagnosis])
        S10([Take quiz])
        S11([Solve puzzle])
        S12([Earn XP, levels, streaks, badges])
        S13([Download PDF certificate])
        S14([View progress by language])
        S15([Manage account])
    end

    Student --- S1
    Student --- S2
    Student --- S3
    Student --- S4
    Student --- S5
    Student --- S8
    Student --- S10
    Student --- S11
    Student --- S12
    Student --- S14
    Student --- S15

    S6 -. include .-> S5
    S7 -. include .-> S6
    S9 -. extend .-> S8
    S13 -. extend .-> S12
    S8 --- Compiler
```

---

## 7. Use Case Diagram: Instructor

```mermaid
flowchart LR
    Instructor(["👤 Instructor"])

    subgraph Instructor_Features["CoSci: Instructor"]
        direction TB
        I1([Sign in])
        I2([View instructor dashboard])
        I3([Review pending lessons])
        I4([Review pending quizzes<br/>and answer keys])
        I5([Approve content])
        I6([Request changes with note])
        I7([Monitor students and attempts])
        I8([View class analytics<br/>weak topics, pass rates])
        I9([Preview lessons, simulations,<br/>quizzes, puzzles])
    end

    Instructor --- I1
    Instructor --- I2
    Instructor --- I3
    Instructor --- I4
    Instructor --- I7
    Instructor --- I8
    Instructor --- I9

    I5 -. extend .-> I3
    I6 -. extend .-> I3
    I5 -. extend .-> I4
    I6 -. extend .-> I4
```

---

## 8. Use Case Diagram: Administrator

```mermaid
flowchart LR
    Admin(["👤 Administrator"])
    Compiler(["⚙️ Hosted Compiler Service"])

    subgraph Admin_Features["CoSci: Administrator"]
        direction TB
        A1([Sign in])
        A2([View admin dashboard])
        A3([Manage users, roles, account status])
        A4([View student profile])
        A5([Manage lessons])
        A6([Fix lesson order])
        A7([Send content for instructor review])
        A8([Publish or unpublish content])
        A9([Manage quizzes])
        A10([Manage puzzles])
        A11([Manage simulations and test cases])
        A12([Validate code with compiler])
        A13([Upload syllabus and generate drafts])
        A14([Manage badges and daily challenges])
        A15([Post announcements])
        A16([View reports and student analytics])
        A17([Configure settings and maintenance])
        A18([View activity logs])
    end

    Admin --- A1
    Admin --- A2
    Admin --- A3
    Admin --- A5
    Admin --- A9
    Admin --- A10
    Admin --- A11
    Admin --- A13
    Admin --- A14
    Admin --- A15
    Admin --- A16
    Admin --- A17
    Admin --- A18

    A4 -. extend .-> A3
    A6 -. extend .-> A5
    A7 -. include .-> A5
    A7 -. include .-> A9
    A8 -. include .-> A7
    A12 -. include .-> A11
    A12 --- Compiler
```

---

## 9. ERD (Entity Relationship Diagram)

CoSci uses **Cloud Firestore** (a NoSQL document database), so each "entity" is
a Firestore collection and each "record" is a document. Relationships are kept
through ID fields (for example `quizzes.lessonId` points to a lesson) and
through subcollections (for example `users/{uid}/lesson_progress`). This ERD
shows only the keys so the relationships are easy to read; the full fields are
in Section 10.

```mermaid
erDiagram
    USERS ||--|| USER_PROFILES : "has gamification profile"
    USERS ||--|| PROGRESS : "has progress summary"
    USERS |o--o| CCS_MASTERLIST : "verified against"
    USERS ||--o{ LESSON_PROGRESS : "completes"
    USERS ||--o{ QUIZ_PROGRESS : "tracks"
    USERS ||--o{ PUZZLE_PROGRESS : "solves"
    USERS ||--o{ CHALLENGE_PROGRESS : "joins"
    USERS ||--o{ LEARNING_ACTIVITY : "logs"
    USERS ||--o{ SIMULATION_ATTEMPTS : "submits"
    USERS ||--o{ CODE_DRAFTS : "saves"
    USERS ||--o{ QUIZ_ATTEMPTS : "takes"
    USER_PROFILES ||--o{ EARNED_BADGES : "earns"
    BADGE_DEFINITIONS ||--o{ EARNED_BADGES : "awarded as"

    LESSONS ||--o{ QUIZZES : "assessed by"
    LESSONS ||--o{ LESSON_PROGRESS : "tracked in"
    LESSONS ||--o{ LESSON_REVISIONS : "versioned in"
    QUIZZES ||--|{ QUIZ_QUESTIONS : "contains"
    QUIZZES ||--|| QUIZ_ANSWER_KEYS : "secured by"
    QUIZ_ANSWER_KEYS ||--|{ ANSWER_KEY_QUESTIONS : "contains"
    QUIZZES ||--o{ QUIZ_ATTEMPTS : "graded in"
    QUIZZES ||--o{ QUIZ_PROGRESS : "tracked in"

    SIMULATIONS ||--o| SIMULATION_PRIVATE_TESTS : "hidden tests"
    SIMULATIONS ||--o{ SIMULATION_ATTEMPTS : "attempted in"
    SIMULATIONS ||--o{ SIMULATION_REVISIONS : "versioned in"
    SIMULATIONS ||--o{ CODE_DRAFTS : "drafted in"
    PUZZLES ||--o{ PUZZLE_PROGRESS : "tracked in"
    DAILY_CHALLENGES ||--o{ CHALLENGE_PROGRESS : "tracked in"

    USERS ||--o{ SYLLABI : "admin uploads"
    SYLLABI ||--o| SYLLABUS_ANALYSIS : "analyzed into"
    SYLLABI ||--o{ CONTENT_GENERATION_JOBS : "generates"
    CONTENT_GENERATION_JOBS ||--o{ LESSONS : "creates drafts"
    USERS ||--o{ LESSONS : "instructor reviews"
    USERS ||--o{ QUIZZES : "instructor reviews"
    USERS ||--o{ ACTIVITY_LOGS : "admin performs"
    USERS ||--o{ SETTINGS_BACKUPS : "admin creates"

    USERS {
        string uid PK
        string role
        string schoolIdHash UK
    }
    USER_PROFILES {
        string uid PK, FK
    }
    PROGRESS {
        string uid PK, FK
    }
    CCS_MASTERLIST {
        string studentNumber PK
    }
    LESSON_PROGRESS {
        string lessonId PK, FK
        string uid FK
    }
    QUIZ_PROGRESS {
        string quizId PK, FK
        string uid FK
    }
    PUZZLE_PROGRESS {
        string puzzleId PK, FK
        string uid FK
    }
    CHALLENGE_PROGRESS {
        string challengeId PK, FK
        string uid FK
    }
    LEARNING_ACTIVITY {
        string id PK
        string uid FK
        string sourceId FK
    }
    SIMULATION_ATTEMPTS {
        string id PK
        string uid FK
        string activityId FK
    }
    CODE_DRAFTS {
        string workspaceId PK
        string uid FK
    }
    QUIZ_ATTEMPTS {
        string id PK
        string userId FK
        string quizId FK
    }
    EARNED_BADGES {
        string badgeId PK, FK
        string uid FK
    }
    BADGE_DEFINITIONS {
        string id PK
    }
    LESSONS {
        string id PK
        string reviewedBy FK
    }
    LESSON_REVISIONS {
        string id PK
        string lessonId FK
    }
    QUIZZES {
        string id PK
        string lessonId FK
        string simulationId FK
        string reviewedBy FK
    }
    QUIZ_QUESTIONS {
        string id PK
        string quizId FK
    }
    QUIZ_ANSWER_KEYS {
        string quizId PK, FK
    }
    ANSWER_KEY_QUESTIONS {
        string questionId PK, FK
        string quizId FK
    }
    SIMULATIONS {
        string id PK
    }
    SIMULATION_PRIVATE_TESTS {
        string simulationId PK, FK
    }
    SIMULATION_REVISIONS {
        string id PK
        string simulationId FK
    }
    PUZZLES {
        string id PK
    }
    DAILY_CHALLENGES {
        string id PK
    }
    SYLLABI {
        string id PK
        string uploadedBy FK
    }
    SYLLABUS_ANALYSIS {
        string id PK
        string syllabusId FK
    }
    CONTENT_GENERATION_JOBS {
        string id PK
        string syllabusId FK
    }
    ACTIVITY_LOGS {
        string id PK
        string adminUid FK
    }
    SETTINGS_BACKUPS {
        string id PK
        string snapshotBy FK
    }
```

---

## 10. Database Schema (Cloud Firestore)

### 10.1 Collection paths

| Collection path | Document ID | Purpose |
|---|---|---|
| `users/{uid}` | Firebase Auth UID | Account, role, academic info, verification status |
| `users/{uid}/lesson_progress/{lessonId}` | Lesson ID | Completed lessons |
| `users/{uid}/quiz_progress/{quizId}` | Quiz ID | Best score and attempts per quiz |
| `users/{uid}/puzzle_progress/{puzzleId}` | Puzzle ID | Solved puzzles |
| `users/{uid}/challenge_progress/{challengeId}` | Challenge ID | Daily challenge progress |
| `users/{uid}/learning_activity/{activityId}` | Auto ID | XP history of every finished activity |
| `users/{uid}/simulation_attempts/{attemptId}` | Auto ID | Code simulation submissions |
| `users/{uid}/code_drafts/{workspaceId}` | Workspace ID | Saved code in the editor |
| `user_profiles/{uid}` | Firebase Auth UID | XP, level, streak, badge count |
| `user_profiles/{uid}/badges/{badgeId}` | Badge ID | Badges the student earned |
| `progress/{uid}` | Firebase Auth UID | Completion counters |
| `lessons/{lessonId}` | Auto ID | Lesson content and approval status |
| `lessons/{lessonId}/revisions/{revisionId}` | Auto ID | Saved earlier versions |
| `quizzes/{quizId}` | Auto ID | Quiz settings and approval status |
| `quizzes/{quizId}/questions/{questionId}` | Auto ID | Questions shown to students (no answers) |
| `quiz_answer_keys/{quizId}/questions/{questionId}` | Question ID | Correct answers, read only by staff and the evaluator |
| `quiz_attempts/{attemptId}` | Auto ID | Graded quiz attempts |
| `simulations/{simulationId}` | Auto ID | Coding tasks and public test cases |
| `simulations/{simulationId}/revisions/{revisionId}` | Auto ID | Saved earlier versions |
| `simulation_private_tests/{simulationId}` | Simulation ID | Hidden test cases |
| `puzzles/{puzzleId}` | Auto ID | Puzzle content |
| `daily_challenges/{challengeId}` | Auto ID | Scheduled challenges |
| `badge_definitions/{badgeId}` | Badge ID | Badge rules |
| `gamification_rules/{ruleId}` | Auto ID | XP and level rules |
| `ccs_masterlist/{studentNumber}` | Student number | Eligible CCS students |
| `announcements/{id}` | Auto ID | Announcements |
| `syllabi/{id}` | Auto ID | Uploaded syllabi |
| `syllabus_analysis/{id}` | Auto ID | Extracted units, topics, outcomes |
| `content_generation_jobs/{id}` | Auto ID | Draft-generation runs |
| `activity_logs/{id}` | Auto ID | Admin audit trail |
| `settings/app_settings` | Fixed | App-wide settings |
| `settings_backups/{id}` | Auto ID | Settings snapshots |

### 10.2 Schema diagram (all fields)

Field types: `string`, `int`, `bool`, `timestamp`, `array`, `map`.

```mermaid
erDiagram
    USERS ||--|| USER_PROFILES : "uid"
    USERS ||--|| PROGRESS : "uid"
    USERS ||--o{ LESSON_PROGRESS : "subcollection"
    USERS ||--o{ QUIZ_PROGRESS : "subcollection"
    USERS ||--o{ PUZZLE_PROGRESS : "subcollection"
    USERS ||--o{ CHALLENGE_PROGRESS : "subcollection"
    USERS ||--o{ LEARNING_ACTIVITY : "subcollection"
    USERS ||--o{ SIMULATION_ATTEMPTS : "subcollection"
    USERS ||--o{ CODE_DRAFTS : "subcollection"
    USER_PROFILES ||--o{ EARNED_BADGES : "subcollection"
    USERS ||--o{ QUIZ_ATTEMPTS : "userId"
    USERS |o--o| CCS_MASTERLIST : "studentNumber"
    BADGE_DEFINITIONS ||--o{ EARNED_BADGES : "badgeId"
    LESSONS ||--o{ QUIZZES : "lessonId"
    LESSONS ||--o{ LESSON_PROGRESS : "lessonId"
    LESSONS ||--o{ LESSON_REVISIONS : "subcollection"
    QUIZZES ||--|{ QUIZ_QUESTIONS : "subcollection"
    QUIZZES ||--|| QUIZ_ANSWER_KEYS : "quizId"
    QUIZ_ANSWER_KEYS ||--|{ ANSWER_KEY_QUESTIONS : "subcollection"
    QUIZZES ||--o{ QUIZ_ATTEMPTS : "quizId"
    QUIZZES ||--o{ QUIZ_PROGRESS : "quizId"
    SIMULATIONS ||--o| SIMULATION_PRIVATE_TESTS : "simulationId"
    SIMULATIONS ||--o{ SIMULATION_ATTEMPTS : "activityId"
    SIMULATIONS ||--o{ SIMULATION_REVISIONS : "subcollection"
    PUZZLES ||--o{ PUZZLE_PROGRESS : "puzzleId"
    DAILY_CHALLENGES ||--o{ CHALLENGE_PROGRESS : "challengeId"
    SYLLABI ||--o| SYLLABUS_ANALYSIS : "syllabusId"
    SYLLABI ||--o{ CONTENT_GENERATION_JOBS : "syllabusId"
    USERS ||--o{ ACTIVITY_LOGS : "adminUid"

    USERS {
        string uid PK "Firebase Auth UID"
        string email "ends with psu.edu.ph"
        string displayName
        string role "student, instructor, admin"
        string program "BSIT, BSCS, BSMath"
        string yearLevel "1st Year, 2nd Year"
        bool isActive
        string accountStatus "active, suspended, archived"
        string idVerificationStatus "required, approved, not_required"
        string schoolIdHash UK "prevents ID reuse"
        map schoolIdVerification "name, number, program"
        string photoUrl
        timestamp createdAt
        timestamp updatedAt
        timestamp lastLoginAt
    }
    USER_PROFILES {
        string uid PK, FK
        string displayName
        string photoUrl
        string bio
        string course
        string yearLevel
        int totalXp
        int points
        int currentLevel
        int streakDays
        int completedChallenges
        int badgesEarned
        timestamp lastActivityAt
        timestamp createdAt
        timestamp updatedAt
    }
    PROGRESS {
        string uid PK, FK
        int completedLessons
        int completedQuizzes
        int completedPuzzles
        int completedChallenges
        int highScoreQuizCount
        int totalEducationalActions
        int totalXp
        int points
        int streakDays
        timestamp lastActivityAt
        timestamp createdAt
        timestamp updatedAt
    }
    CCS_MASTERLIST {
        string studentNumber PK "e.g. 21-UR-0001"
        string name
        string program
        bool active
    }
    LESSON_PROGRESS {
        string lessonId PK, FK
        string title
        bool completed
        timestamp completedAt
        timestamp updatedAt
    }
    QUIZ_PROGRESS {
        string quizId PK, FK
        int bestScore
        int attempts
        bool passed
        timestamp completedAt
    }
    PUZZLE_PROGRESS {
        string puzzleId PK, FK
        int bestScore
        int attempts
        bool isCompleted
        timestamp completedAt
    }
    CHALLENGE_PROGRESS {
        string challengeId PK, FK
        string status
        timestamp completedAt
    }
    LEARNING_ACTIVITY {
        string id PK
        string type "lesson, quiz, puzzle, simulation, challenge"
        string sourceId FK
        string title
        int xpAwarded
        int scorePercent
        timestamp completedAt
    }
    SIMULATION_ATTEMPTS {
        string id PK
        string activityId FK
        int activityVersion
        string title
        string topic
        string language
        string sourceCode
        string output
        string compilerStatus
        string errorCategory
        string submissionStatus
        string result
        int passedTests
        int totalTests
        int executionTimeMs
        timestamp createdAt
    }
    CODE_DRAFTS {
        string workspaceId PK
        string language
        string sourceCode
        timestamp updatedAt
    }
    EARNED_BADGES {
        string badgeId PK, FK
        string title
        string description
        string iconName
        string accentHex
        string milestoneLabel
        timestamp unlockedAt
    }
    BADGE_DEFINITIONS {
        string id PK
        string title
        string description
        string iconName
        string accentHex
        string milestoneLabel
        map criteria
    }
    GAMIFICATION_RULES {
        string id PK
        string ruleType
        string description
        string targetModule
        int xpAmount
        int level
        int xpRequired
        timestamp updatedAt
    }
    LESSONS {
        string id PK
        string title
        string description
        string topic
        string language "C++, Java, JavaScript"
        string difficulty
        string errorFocus
        int sortOrder
        int estimatedMinutes
        array audiencePrograms
        array yearLevels
        string learningObjective
        array keyConcepts
        string prerequisites
        string introduction
        array algorithmSteps
        string workedExample
        array commonMistakes
        string summary
        string pseudocode
        string sourceCode
        string standardInput
        string expectedOutput
        bool compilerValidated
        timestamp compilerValidatedAt
        bool isPublished
        string reviewStatus "pending, approved, changes_requested"
        string reviewedBy FK
        string reviewNote
        timestamp submittedForReviewAt
        timestamp createdAt
        timestamp updatedAt
    }
    LESSON_REVISIONS {
        string id PK
        map data "copy of the lesson"
        string snapshotBy
        timestamp snapshotAt
    }
    QUIZZES {
        string id PK
        string lessonId FK
        string simulationId FK
        string title
        string description
        string topic
        string language
        string difficulty
        string errorFocus
        int sortOrder
        int passingScore
        int attemptLimit
        int xpReward
        bool shuffleQuestions
        array audiencePrograms
        array yearLevels
        bool isPublished
        string reviewStatus
        string reviewedBy FK
        string reviewNote
        timestamp createdAt
        timestamp updatedAt
    }
    QUIZ_QUESTIONS {
        string id PK
        string questionText
        string questionType
        string codeSnippet
        array options
        int sortOrder
    }
    QUIZ_ANSWER_KEYS {
        string quizId PK, FK
    }
    ANSWER_KEY_QUESTIONS {
        string questionId PK, FK
        string correctAnswer
        string explanation
    }
    QUIZ_ATTEMPTS {
        string id PK
        string userId FK
        string quizId FK
        string title
        int scorePercent
        int correct
        int total
        bool passed
        int attemptNumber
        map answers
        map questionOutcomes
        string language
        string topic
        string errorFocus
        string program
        string yearLevel
        timestamp createdAt
    }
    SIMULATIONS {
        string id PK
        string title
        string description
        string topic
        string language
        string difficulty
        string errorFocus
        string problemGoal
        string inputsDescription
        string codeSnippet
        string stdin
        string expectedOutput
        array hints
        array algorithmSteps
        array keyConcepts
        array commonMistakes
        array executionSteps
        array testCases "public tests"
        int hiddenTestCount
        int xpReward
        int version
        array audiencePrograms
        array yearLevels
        bool compilerValidated
        bool isPublished
        timestamp updatedAt
    }
    SIMULATION_PRIVATE_TESTS {
        string simulationId PK, FK
        array testCases "hidden tests"
    }
    SIMULATION_REVISIONS {
        string id PK
        map data
        string snapshotBy
        timestamp snapshotAt
    }
    PUZZLES {
        string id PK
        string title
        string description
        string type "order, bug, output"
        string topic
        string language
        string difficulty
        array codeLines
        array scrambledLines
        array correctOrder
        string codeSnippet
        int bugLineIndex
        array issueOptions
        string correctIssueId
        array outputChoices
        string correctOutputId
        string hint
        string explanationHint
        int xpReward
        array audiencePrograms
        array yearLevels
        bool isPublished
    }
    DAILY_CHALLENGES {
        string id PK
        string title
        string description
        string challengeType
        string date
        string status "draft, active, archived"
        int xpReward
    }
    ANNOUNCEMENTS {
        string id PK
        string title
        string message
        string targetAudience
        bool isPublished
        timestamp createdAt
        timestamp updatedAt
    }
    SYLLABI {
        string id PK
        string title
        string courseCode
        string courseName
        string programmingLanguage
        string yearLevel
        string term
        string fileName
        string fileType
        string fileUrl
        int fileSizeBytes
        string analysisStatus
        string uploadedBy FK
        string uploadedByEmail
        timestamp updatedAt
    }
    SYLLABUS_ANALYSIS {
        string id PK
        string syllabusId FK
        string courseCode
        string courseTitle
        string courseDescription
        string programmingLanguage
        string yearLevel
        array units
        array topics
        array intendedLearningOutcomes
        array prerequisiteTopics
        array conceptProgression
        bool manualEditsApplied
        timestamp analyzedAt
    }
    CONTENT_GENERATION_JOBS {
        string id PK
        string syllabusId FK
        string syllabusTitle
        string contentType "lesson, quiz, puzzle, simulation"
        string status
        int generatedCount
        int failedCount
        array generatedIds
        timestamp createdAt
        timestamp updatedAt
    }
    ACTIVITY_LOGS {
        string id PK
        string adminUid FK
        string adminEmail
        string actionType
        string targetModule
        string targetId
        string description
        map previousValue
        map newValue
        timestamp timestamp
    }
    SETTINGS {
        string id PK "app_settings"
        array topics
        map moduleVisibility
        map adminRoles
        bool maintenanceMode
        string maintenanceMessage
    }
    SETTINGS_BACKUPS {
        string id PK
        map settings
        string snapshotBy
        timestamp snapshotAt
    }
```
