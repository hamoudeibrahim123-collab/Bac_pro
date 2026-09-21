# Copilot Instructions for Bac_pro

## Project overview

This repository is a professional Arabic RTL offline-first Android study application for baccalaureate students built with Flutter and Dart.

The app must stay aligned with the following product goals:

- Subjects, lessons, mastery tracking, tasks, smart study planning
- Pomodoro and focus sessions
- Flashcards and spaced repetition
- Question bank, quizzes, mock exams, and exam preparation flows
- Mistake tracking and review cycles
- Reviews, statistics, goals, GPA, notes, formulas, and notifications
- Backup/restore, theme customization, and offline-first behavior
- Local on-device AI for summarization, question generation, flashcards, explanations, mistake explanations, and adaptive difficulty

The app is designed for Arabic RTL mobile UX first, with a professional educational experience for phone screens.

## Architectural principles

### 1. Keep the architecture scalable and feature-oriented

Use a clear feature-first structure under `lib/features/`.

Each feature should generally be organized around the following responsibilities:

- `presentation`: screens, widgets, dialogs
- `application` or `providers`: Riverpod providers and state management
- `domain`: business rules, calculation logic, and reusable models
- `data`: repository or service access for the feature

Keep feature modules cohesive and separated from unrelated concerns.

### 2. Drift/SQLite is the source of truth

- The authoritative data layer is Drift with SQLite.
- All persistent app state should be stored in the local database, not in browser-like storage, not in ephemeral memory as the primary state.
- Prefer typed database tables, DAOs, and repository abstractions over ad hoc raw SQL in UI code.
- Use proper Drift migrations when changing the schema.
- Never manually edit generated `.g.dart` files.
- Regenerate code only through the proper Drift/`build_runner` workflow.

### 3. Keep UI, state, business logic, and data access separated

- UI widgets should be thin and declarative.
- Business logic must stay out of screens and widgets when possible.
- Riverpod should manage app state and dependency wiring.
- Data access belongs in repositories or database access layers, not in widget build methods.
- Screen code should not directly implement core study logic or AI orchestration.

### 4. Never use localStorage or browser-local persistence patterns

This project is a native offline-first mobile app.

Do not use:

- browser `localStorage`
- web-only client-side persistence patterns
- runtime-only in-memory persistence as the system of record

Use the Drift database and explicit repository layers instead.

### 5. Arabic RTL and mobile-first UX are core requirements

- Assume Arabic RTL by default in all UI work.
- Layouts must work naturally for phone-sized screens, not desktop-first assumptions.
- Use directional layout patterns appropriate for RTL: start/end alignment, mirrored iconography, logical ordering, and careful handling of text alignment and spacing.
- Prefer readable, focused educational interfaces with clear hierarchy and high legibility.
- Do not introduce LTR assumptions into layouts, patterns, or user flows.

## Current project structure

The codebase already has the following foundational structure:

- `lib/main.dart` — app bootstrap
- `lib/app/app.dart` — app shell and app-level configuration
- `lib/core/router/app_router.dart` — GoRouter navigation configuration
- `lib/core/theme/app_theme.dart` — theme definition
- `lib/core/widgets/app_shell.dart` — bottom navigation and shell
- `lib/database/` — Drift schema, generated code, and database provider
- `lib/features/` — feature-oriented modules such as dashboard, subjects, tasks, pomodoro, settings, etc.

This structure should be preserved and extended, not flattened or rewritten unnecessarily.

## Data and domain model expectations

The application domain centers on academic study and learning progress.

Feature areas to support over time include:

- subjects
- lessons
- mastery tracking
- tasks and planning
- smart study scheduling
- pomodoro / focus sessions
- flashcards and spaced repetition
- question bank and quiz generation
- mock exams and results
- mistake tracking and review
- statistics and performance analysis
- goals and progress tracking
- GPA and academic summaries
- notes and formulas
- notifications and reminders
- backup/restore
- theme configuration
- local AI assistance

Treat the database schema as the long-term contract of the app. Add new tables or columns using safe Drift migrations rather than adding hidden state outside the database.

## Local AI requirements

Local AI is a core feature, not an optional integration.

The app must support:

- summarization of lessons and notes
- question generation
- flashcard creation and review assistance
- explanations of mistakes and concepts
- adaptive difficulty based on user performance
- study guidance from local model inference

Implementation rules:

- Use a replaceable AI abstraction interface so model selection can change without rewriting the application.
- Keep AI integration behind a clear service boundary.
- Design for on-device/offline inference.
- Prefer a small, efficient, quantized Android model later for local execution.
- Never embed API keys, secrets, or credentials into source code.
- Never rely on remote cloud-only AI behavior as the primary experience.

## Quality and maintenance requirements

### Preserve existing working code

- Do not rewrite or delete the project unnecessarily.
- Do not remove functional code that already works.
- Keep changes surgical and incremental.
- Favor extension and integration over large “from scratch” rewrites.

### Work in large coherent batches

- Make substantial but coherent changes in grouped batches rather than tiny fragmented edits.
- Combine related edits that belong to the same feature or layer.
- Keep each batch focused and reviewable.

### Validation after changes

After making changes, run the following before considering the work complete:

1. `dart format` on the modified Dart files
2. `flutter analyze`
3. relevant tests for the affected area

If issues arise, fix the related errors before finishing the task.

## Coding guidelines

- Prefer explicit, readable Dart code over clever or over-abstracted solutions.
- Follow existing naming and architecture conventions already present in the project.
- Keep modifications consistent with the current Flutter/Riverpod/Drift/GoRouter setup.
- Use dependency injection through providers and repository boundaries, not hidden global state.
- Keep generated files out of manual edits; use code generation tooling instead.
- Favor offline-first, local-only persistence and local processing.
- Prefer stable, maintainable patterns over experimental shortcuts.

## Examples of correct behavior

Good changes include:

- adding a new Drift table with a migration when introducing a new persistent domain concept
- implementing a feature under `lib/features/...` with a provider and repository layer
- keeping an Arabic RTL UI consistent with the app’s educational design goals
- adding a local AI service behind an interface so different models can be swapped later

Bad changes include:

- using browser local storage for app state
- editing generated database code manually
- embedding secrets or API keys in source code
- placing database logic directly inside widgets
- introducing LTR assumptions or desktop-centric layouts in a mobile-first Arabic app
- replacing the project architecture with unrelated patterns

## Golden rule

Preserve the existing app and build on top of the current architecture with careful, scalable, feature-oriented changes. The database, local-first design, and on-device AI model strategy are central to the product and must remain intact across future enhancements.
