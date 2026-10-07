# Bac Pro — Architecture Audit Report
## Complete System Analysis & Recommendations

**Date:** 2026-10-07  
**Project:** Bac Pro (v1.3.1+5)  
**Stack:** Flutter + Riverpod + Drift + FastAPI + PostgreSQL  
**Audit Level:** Deep dive across database, services, features, and UI layer

---

## 1. EXECUTIVE SUMMARY

### Current State
**What Exists:**
- ✅ Offline-first Drift/SQLite database with 16 core tables
- ✅ Adaptive study engine with mastery calculation (basic but functional)
- ✅ Local AI via Llama-Flutter (Qwen3 4B + Qwen2.5 1.5B models)
- ✅ Curriculum-based AI search (PDF chunks + web fallback + local LLM)
- ✅ Basic learning loop: Study → Questions → Mistakes → Reviews → Adaptive Plan
- ✅ Voice tutor (speech-to-text + TTS)
- ✅ OCR (Google MLKit)
- ✅ Image solution analyzer
- ✅ Spaced repetition (Reviews table + scheduling)
- ✅ Dashboard, onboarding, exam simulation, settings
- ✅ FastAPI backend with auth, audit logs, refresh tokens
- ✅ Docker-based deployment
- ✅ GitHub Actions CI/CD pipeline
- ✅ Comprehensive README + migration strategy

**Foundation Quality:** 7/10
- Architecture is sensible (offline-first, AI-first, curriculum-driven)
- Core principles are sound
- Code is testable
- Missing: Knowledge graph, deeper mastery metrics, proper error handling

---

## 2. DATABASE ARCHITECTURE AUDIT

### Current Schema (v13)

#### Tables Present (16 total):
```
1. Subjects          → Material/subjects (math, physics, etc.)
2. Lessons           → Individual lessons within subjects
3. Tasks             → Daily tasks/homework
4. Flashcards        → Spaced-repetition cards
5. Questions         → Question bank
6. Mistakes          → Logged errors (mastery < 80)
7. Reviews           → Spaced-repetition schedule
8. Notes             → Student notes
9. Formulas          → Formula reference
10. StudySessions    → Focus sessions with duration
11. CurriculumDocuments → Imported PDFs
12. CurriculumChunks → Indexed PDF text
13. ExamPapers       → Exam definitions
14. ExamQuestions    → Individual exam questions
15. ExamAttempts     → Completed exams
16. ExamAttemptAnswers → Individual answers
```

### Critical Gaps:

#### Missing Foundational Tables
- ❌ `StudentProfiles` / `Users` (no local student context)
- ❌ `Branches` (Syrian Bac: Science, Math, Arabic)
- ❌ `StudyPlans` (generated adaptive plan)
- ❌ `KnowledgeGraph` (concepts, prerequisites, dependencies)
- ❌ `MasteryRecords` (history of mastery changes)
- ❌ `QuestionAttempts` (per-question attempt tracking)
- ❌ `Goals` / `Streaks` / `XP` (explicit gamification data)
- ❌ `AIConversations` / `AIMessages` (tutor chat history)
- ❌ `StudentLearningMemory` (in-memory only, not persisted)
- ❌ `NotificationQueue` (notifications only sent, not queued)
- ❌ `SyncMetadata` (no offline-sync tracking)
- ❌ `DiagnosticResults` (level test results)
- ❌ `Attachments` (links to images, files)

### Database Quality Issues

**Mastery Calculation:**
- Single `mastery` integer (0-100) on Lessons and Mistakes
- Missing: confidence, last_reviewed, next_review, attempts_count, error_type
- `Reviews.quality` is nullable and rarely used
- No temporal tracking (when was mastery achieved?)

**Study Sessions:**
- Only has `durationMinutes`, `isFocusSession`, `sessionType`
- Missing: focus_type, interruptions, distraction_count, learned_concepts

**Questions:**
- No attempt tracking (link to lesson/concept)
- Missing: correct_count, attempt_count, last_attempted, average_time
- No difficulty_history (changes over time)

**Mistakes:**
- `category` is just a string ("understanding" hardcoded)
- Missing: root_cause, error_pattern, consecutive_errors, correction_attempts
- No temporal clustering (are these errors recent or old?)

**Exam Tracking:**
- `ExamAttempts` has basic accuracy but no detailed analytics
- Missing: time_per_question, confidence_per_question, topic_performance

### Migration Strategy
- Currently at v13
- Uses if-else onUpgrade strategy (works but not scalable)
- No explicit migration files (different from server approach)
- Safe: idempotent indexes, proper foreign keys

### Recommendation
**Redesign database to support Knowledge Graph + Mastery State + Learning Memory**

---

## 3. ADAPTIVE LEARNING ENGINE AUDIT

### Current Implementation

**File:** `lib/core/services/study_intelligence/adaptive_study_engine.dart`

**What It Does:**
1. Takes subjects, lessons, mistakes, sessions, tasks, reviews, exams, attempts
2. Calculates priority for each subject based on:
   - Mastery gap (target - current)
   - Mistake count
   - Due mistakes (nextReviewAt <= now)
   - Due reviews
   - Due tasks
   - Exam pressure (days until exam)
   - Exam accuracy penalty
   - Recent study time
3. Returns top 3-5 recommended study actions

**Priority Scoring:**
```dart
score = gap * 2 + mistakes * 8 + dueMistakes * 7 + dueReviews * 5 
      + dueTasks * 4 + examPressure + examAccuracyPenalty 
      + (recentStudy == 0 ? 15 : 0) + diagnosticGap * 3
```

**Allocated Time:**
- 30 mins if weak start, gap >= 35%, 3+ mistakes, or exam accuracy < 85%
- 20 mins if due reviews
- 15 mins default
- Clamped to available time

**Quality: 6/10**

### Strengths
- ✅ Multi-factor scoring (not just mastery %)
- ✅ Exam pressure awareness
- ✅ Diagnostic score integration
- ✅ Testable (has unit tests)
- ✅ Returns prioritized list of actions

### Weaknesses
- ❌ **No temporal decay** — Old mistakes weighted same as recent ones
- ❌ **No prerequisite handling** — Doesn't detect concept dependencies
- ❌ **Binary mastery** — Treats 79% same as 0%
- ❌ **No confidence level** — All 80%+ mastery treated equally
- ❌ **No time-based adaptation** — Plan doesn't change during day
- ❌ **No burnout detection** — Doesn't reduce load if student struggling
- ❌ **Hardcoded weights** — No learning or tuning
- ❌ **No predictive modeling** — Reactive only, not proactive
- ❌ **No real spaced-repetition math** — Uses `nextReviewAt` but no SM-2 / FSRS

### Mastery Engine Issues

**File:** `lib/core/services/study_intelligence/study_intelligence.dart`

```dart
static MasteryUpdate update({
  required int currentMastery,
  required bool correct,
  required int difficulty,
  int responseTimeSeconds = 0,
}) {
  // Simplified logic:
  final newMastery = correct ? currentMastery + 10 : currentMastery - 15;
  final days = correct ? (difficulty + 2) : 1;
  // ...
}
```

**Issues:**
- ❌ Very basic delta (+10 / -15)
- ❌ No confidence interval
- ❌ No response time impact
- ❌ No prerequisite mastery check
- ❌ No burnout recovery

### Learning Report

**File:** `lib/core/services/study_intelligence/student_learning_report.dart`

Simple aggregation:
- Lesson count, mastered count, weak count
- Open mistakes count
- Exam accuracy %
- Text headline + actions

**Quality: 5/10**
- ❌ No deep insights
- ❌ No patterns detected
- ❌ Static recommendation engine
- ❌ No predictive readiness

---

## 4. AI/KNOWLEDGE SYSTEM AUDIT

### Current Architecture

**Local AI:**
- Llama-Flutter Android (Qwen3 4B or Qwen2.5 1.5B)
- Lazy-loaded on first use
- Supports streaming output
- No context window management

**Curriculum Retrieval:**
- PDF chunks indexed in SQLite
- Simple keyword + TF-IDF scoring
- Exact match priority
- Stop word filtering
- Supports subject + lesson scoping

**Web Search Fallback:**
- DuckDuckGo via ddgs Python lib (server-side)
- Only used if no local match
- Results curated by whitelist

**AI Output:**
- Prompt templates for different scenarios (tutor, review, generation)
- Streaming token callback
- No structured validation
- No re-generation on failure

### Strengths
- ✅ Curriculum-first approach (correct principle)
- ✅ Offline-capable
- ✅ Local model management (download + verify SHA256)
- ✅ Stop word filtering for better search
- ✅ Web search as fallback, not default
- ✅ Voice + TTS integration
- ✅ OCR for image input

### Critical Weaknesses

#### 1. **Structured Output Validation: MISSING**
- AI generates text, but no schema validation
- Generated questions could be malformed
- No JSON parsing with fallback
- Generated flashcards not validated

Example:
```dart
Future<List<Map<String, dynamic>>> generateQuestionsStructured(String content) async {
  final raw = await engine.generateQuestions(content);
  // No validation! Raw LLM output directly returned.
  try {
    return jsonDecode(raw) as List<Map<String, dynamic>>;
  } catch (_) {
    return []; // Silent failure
  }
}
```

#### 2. **Knowledge Graph: NOT IMPLEMENTED**
- No dependency tracking (prerequisite mastery)
- No concept hierarchy
- Questions mapped only to lessons, not to concepts
- No way to detect "gap in fundamentals"

#### 3. **AI Context Management: POOR**
- StudentLearningMemory built on-demand, not cached
- No concept-aware prompting
- No adaptive difficulty injection into prompts
- No recent error injection

#### 4. **AI Safety: MINIMAL**
- No prompt injection defense
- No rate limiting on generation
- No cost tracking (LLM tokens)
- No audit logging of AI decisions

#### 5. **AI Output Quality: UNVALIDATED**
Generated questions not checked for:
- ❌ Answer consistency
- ❌ Difficulty calibration
- ❌ Curriculum alignment
- ❌ Duplication

#### 6. **Curriculum Indexing: BASIC**
- Simple TF-IDF, no semantic search
- No embedding-based retrieval
- No multi-turn RAG
- Chunks static, no re-ranking

#### 7. **Web Search: LIMITED**
- Single provider (DuckDuckGo)
- Results not re-ranked by relevance
- No deduplication
- No source credibility scoring

---

## 5. FEATURE COMPLETENESS AUDIT

### Implemented & Functional
- ✅ Dashboard (home screen with daily plan)
- ✅ Onboarding (branch, study time, goals)
- ✅ Diagnostic exam
- ✅ Subject selection
- ✅ Lessons (CRUD, mastery)
- ✅ Study sessions (Pomodoro + focus timer)
- ✅ Questions (quiz mode)
- ✅ Exams (mock exams with attempt tracking)
- ✅ Mistakes (error logging + review)
- ✅ Reviews (spaced-rep schedule)
- ✅ Flashcards (basic SR cards)
- ✅ Notes + Formulas (reference library)
- ✅ Statistics (basic aggregations)
- ✅ AI Tutor (local LLM + web search)
- ✅ Settings (language, theme, auth)
- ✅ Backup/Restore (JSON export/import)
- ✅ Authentication (server-side optional)

### Placeholders / Incomplete
- 🟡 **Gamification**: XP/level system exists but not tied to real achievements
- 🟡 **Notifications**: Hardcoded, no intelligent scheduling
- 🟡 **Goals**: Goal creation exists but no tracking/progress
- 🟡 **Curriculum**: PDF import works but no semantic indexing
- 🟡 **AI Conversation Memory**: Built per-session, not persisted
- 🟡 **Exam Analysis**: Shows score but no breakdown
- 🟡 **Time Management**: No analysis of study efficiency

### Missing (Not Even Started)
- ❌ **Knowledge Graph**: No concept mapping, prerequisites
- ❌ **Burnout Detection**: No fatigue/overload sensing
- ❌ **Smart Recovery**: No catch-up planning after break
- ❌ **Confidence Calibration**: No meta-cognitive tracking
- ❌ **Voice Explanation Generation**: TTS works, but no voice-based tutoring
- ❌ **Microlearning**: No 3-5 minute sessions
- ❌ **Smart Retry**: No adaptive re-testing
- ❌ **Weakness Coach**: No targeted intervention
- ❌ **Group Study**: No collaboration features
- ❌ **Parent/Teacher Mode**: No oversight or delegation

---

## 6. ARCHITECTURAL PATTERNS AUDIT

### What's Done Well
- ✅ **Offline-first**: Local Drift as source of truth
- ✅ **Dependency injection via Riverpod**: Clean state management
- ✅ **Repository pattern**: Clean data access layer
- ✅ **Service-oriented**: AI, planning, sync as separate services
- ✅ **Branch scoping**: Multi-subject handling
- ✅ **Provider composition**: Riverpod providers can depend on other providers
- ✅ **Error handling in UI**: RefreshIndicator + error states
- ✅ **Testable services**: Core services can be unit tested

### Architecture Weaknesses

#### 1. **Business Logic in Widgets**
- Dashboard has complex calculation logic
- Study plan generation mixed with UI state
- No clear separation between presentation and domain

#### 2. **Flat Feature Structure**
- Each feature has screen + repo, but no layered architecture
- No entity/model classes with business methods
- No use case / application service layer

#### 3. **No Error Handling Framework**
- Silent failures with catch (_) {}
- No error recovery
- No user-friendly error messages
- No diagnostic logging

#### 4. **State Management Complexity**
- Multiple overlapping providers
- No clear data flow
- Hard to debug state changes
- No state persistence beyond DB

#### 5. **No API / Provider Abstraction**
- LocalAIEngine directly instantiated
- Web search not abstractable
- Can't swap implementations easily
- Hard to test with mocks

#### 6. **Missing Domain Model**
- Entities are DB tables
- No business rules in entities
- No validation layer
- No aggregate roots

---

## 7. CODE QUALITY & MAINTAINABILITY

### Positive Indicators
- ✅ Consistent naming conventions (Arabic + English mix)
- ✅ Type safety (mostly)
- ✅ Null safety used (some nullable columns)
- ✅ Comments in Arabic for clarity
- ✅ Some unit tests present
- ✅ CI/CD pipeline exists
- ✅ README is comprehensive

### Issues
- ❌ Limited test coverage (no E2E, limited widget tests)
- ❌ Some // TODO comments
- ❌ Duplicate logic (mastery calculation in multiple places)
- ❌ Magic numbers hardcoded in services
- ❌ No lint rules enforced
- ❌ No code review process documented
- ❌ Generated Drift files not excluded from linting

---

## 8. PERFORMANCE AUDIT

### Database Performance
- ✅ Indexes on key columns (exam attempts, curriculum docs)
- ✅ Drift generates efficient queries
- ⚠️ No query optimization for dashboard (might run 10+ queries)
- ⚠️ Large screens with ListViews not virtualized in some places

### AI Performance
- ⚠️ Local model loaded into memory (~2.5 GB for Qwen3)
- ⚠️ No streaming support in all AI endpoints
- ⚠️ No token budgeting for responses
- ⚠️ Web search can be slow (no caching)

### UI Performance
- ✅ Flutter compilation optimized
- ⚠️ Dashboard rebuilds all data on every visit
- ⚠️ No pagination for large lists
- ⚠️ Animations not specified (might be jank on low-end devices)

---

## 9. SECURITY AUDIT

### Backend (FastAPI + PostgreSQL)
- ✅ JWT tokens (15-min access, 30-day refresh)
- ✅ Argon2id password hashing
- ✅ CORS whitelist
- ✅ X-Forwarded-Proto check
- ✅ Non-root container
- ✅ Secrets in .env (not committed)
- ✅ Audit logging with hashed IPs
- ✅ Rate limiting on auth endpoints
- ❌ No HTTPS requirement in code (depends on reverse proxy)
- ❌ No request signing for sync
- ❌ No encryption at rest for sensitive fields

### Mobile App
- ✅ Secrets not hardcoded
- ✅ flutter_secure_storage for tokens
- ✅ No sensitive logs in production
- ❌ No certificate pinning
- ❌ No code obfuscation
- ❌ No tamper detection
- ❌ No input validation layer

### Data Privacy
- ✅ Local study data not sent to server
- ✅ Optional auth (works offline)
- ❌ AI conversations not encrypted
- ❌ No user data export/delete API
- ❌ No GDPR compliance features

---

## 10. TESTING AUDIT

### Existing Tests
- ✅ `adaptive_study_intelligence_test.dart` (10 tests)
- ✅ `notes_formulas_test.dart` (5 tests)
- ✅ `screen_smoke_test.dart` (basic smoke tests)

**Coverage:** ~2-3% estimated

### What's NOT Tested
- ❌ Mastery calculations
- ❌ AI output validation
- ❌ Curriculum retrieval scoring
- ❌ Exam grading logic
- ❌ Spaced-repetition scheduling
- ❌ Study plan generation (beyond basic flow)
- ❌ Database migrations
- ❌ All feature screens (manual testing only)
- ❌ Error handling paths
- ❌ Sync logic (none implemented)
- ❌ Authentication flows
- ❌ End-to-end user journeys

---

## 11. DEPLOYMENT & DEVOPS

### CI/CD Pipeline
- ✅ GitHub Actions workflow
- ✅ Dart format check
- ✅ flutter analyze
- ✅ flutter test
- ✅ APK build
- ❌ No automated testing on emulator
- ❌ No release artifact versioning
- ❌ No beta/staging channel

### Docker & Server
- ✅ docker-compose setup
- ✅ Separate app + DB networks
- ✅ Migration strategy
- ✅ Environment-based config
- ❌ No health checks
- ❌ No auto-restart on crash
- ❌ No resource limits
- ❌ No monitoring/alerting

---

## 12. TECHNICAL DEBT SUMMARY

### High Priority (Blocks New Features)
1. **Knowledge Graph** — Needed for prerequisite handling
2. **Structured Output Validation** — AI output could break features
3. **Domain Model Layer** — Business logic in widgets
4. **Error Handling Framework** — Silent failures everywhere
5. **Database Redesign** — Missing critical tracking columns

### Medium Priority (Degrades Maintainability)
6. Duplicate mastery calculation logic
7. No abstract AI provider interface
8. Hardcoded magic numbers
9. Incomplete test coverage
10. No API layer abstraction

### Low Priority (Polish & Performance)
11. Caching strategies
12. Query optimization
13. UI performance (virtualization)
14. Code obfuscation/security hardening
15. Analytics & observability

---

## 13. RECOMMENDATIONS FOR NEW BUILD

### Phase 0: Architecture Foundation
1. **Create domain model layer** with entities, aggregates, value objects
2. **Implement error handling framework** with custom exceptions
3. **Design API abstraction** for all external services
4. **Plan Knowledge Graph** schema
5. **Setup proper logging** and observability

### Phase 1: Database Redesign
1. Extend schema with missing tables (knowledge graph, tracking, memory)
2. Refactor mastery to multi-metric model
3. Add temporal tracking to key entities
4. Create migration framework

### Phase 2: Learning Engine Enhancement
1. Implement FSRS-based spaced repetition
2. Add prerequisite-aware planning
3. Build knowledge gap detector
4. Implement confidence calibration
5. Add burnout detection

### Phase 3: AI System Redesign
1. Build output validation layer
2. Implement semantic curriculum indexing
3. Create AI provider abstraction
4. Add context-aware prompting
5. Build AI safety guardrails

### Phase 4: Feature Maturation
1. Complete gamification system
2. Implement smart notifications
3. Build exam breakdown analysis
4. Add time-based adaptation
5. Create debugging interfaces

### Phase 5: Production Hardening
1. Complete test suite (unit, integration, E2E)
2. Performance optimization
3. Security hardening
4. Observability & monitoring
5. Release pipeline

---

## 14. PRODUCT VISION ALIGNMENT

**Current State:** 60% toward "Adaptive Learning Intelligence System"

**Strengths Aligned with Vision:**
- ✅ Offline-first
- ✅ AI-integrated
- ✅ Curriculum-aware
- ✅ Learns from mistakes
- ✅ Adapts plan

**Major Gaps:**
- ❌ Knowledge graph (no concept understanding)
- ❌ Deep mastery modeling (no confidence, no patterns)
- ❌ Predictive planning (only reactive)
- ❌ Personalization (no learning style, no preferences)
- ❌ Intelligent error intervention (no root cause analysis)
- ❌ Multimodal learning (voice/OCR exist but not integrated)

---

## CONCLUSION

**Bac Pro has a solid foundation but needs significant architectural work to become a production-grade adaptive learning system.**

The project successfully implements:
- Offline-first architecture
- Basic adaptive planning
- Local AI integration
- Curriculum retrieval
- Error tracking and spaced repetition

To reach "production-ready intelligent tutoring system" status, the new build must:
1. **Add Knowledge Graph** for concept-level understanding
2. **Deepen Mastery Modeling** with multiple metrics
3. **Implement Output Validation** for all AI generation
4. **Build Proper Domain Layer** to encode business rules
5. **Complete Error Handling** and observability
6. **Expand Test Coverage** significantly
7. **Implement Sync & Backend** for collaboration features

The roadmap should prioritize: Foundation → Learning Core → Study UX → Exams → AI → Multimodal → Backend → Polish.

---

**Next Step:** Create FEATURE_MATRIX.md detailing what to keep, what to improve, and what to build from scratch.
