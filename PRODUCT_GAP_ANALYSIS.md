# Feature Matrix

## Keep and evolve

| Area | Status | Assessment | Action |
|---|---|---|---|
| Offline-first local database | Keep | Strong foundation | Extend with knowledge graph, learning memory, and student profile metadata |
| Adaptive study planner | Keep | Good baseline | Replace one-dimensional mastery with multi-factor mastery model |
| Curriculum-first AI tutor | Keep | Strong differentiator | Add strict validation and evidence-based generation pipeline |
| Mistake tracking | Keep | Valuable | Upgrade to mistake intelligence with root-cause classification |
| Spaced repetition | Keep | Useful | Move to FSRS-like schedule with confidence + difficulty |
| Pomodoro focus sessions | Keep | Valid | Tie to subject/concept and study outcome |
| Exam simulation | Keep | Good | Add adaptive exam engine and exam readiness reasoning |
| Backup / restore | Keep | Useful | Add integrity checks and conflict-safe restore |
| Settings / theme | Keep | Useful | Add profile config and accessibility settings |

## Improve or refactor

| Area | Status | Assessment | Action |
|---|---|---|---|
| Database schema | Improve | Missing learning graph and profile metadata | Add knowledge nodes, edges, profiles, study plans, and mastery snapshots |
| AI validation | Improve | Missing safety & structured output checks | Add parser + schema validation + curriculum validation |
| UI architecture | Improve | Business logic leaks into screens | Encapsulate in domain/application services |
| Diagnostics & observability | Improve | Basic logging only | Add structured app logger and error model |
| Goals / gamification | Improve | Not tied to real learning behaviors | Link XP to mastery improvements and streaks |
| Notifications | Improve | Too generic | Use due-review and weakness-triggered messages |

## Replace or rebuild

| Area | Status | Assessment | Action |
|---|---|---|---|
| Mastery scoring | Replace | Too simplistic | Move to composite mastery + confidence + retrieval + difficulty metrics |
| Learning plan generation | Replace | Reactive and coarse | Add concept-aware plan engine with time-aware planning |
| Exam readiness model | Replace | Single number is insufficient | Add subject/topic readiness and reasoning |
| AI provider abstraction | Replace | Direct implementations inside features | Add provider interface with local/hybrid/remote strategy |
| Student memory | Replace | In-memory only | Persist memory snapshots and concept-level history |

## Add new

| Area | Status | Assessment | Action |
|---|---|---|---|
| Knowledge graph | Add | Critical for true adaptive learning | Concept → skill → prerequisite model |
| Learning memory | Add | Necessary for real personalization | Persist student strengths, weak spots, and error patterns |
| Burnout detector | Add | High value | Detect overload and lower session intensity |
| Confidence calibration | Add | High value | Compare perceived confidence to actual results |
| Weakness heatmap | Add | High value | Visualize subject/topic risk |
| Study recovery planner | Add | Required | Rebuild plan after missed days |
| Structured AI safety layer | Add | Critical | Validate curriculum and answer integrity |

## Out of scope for next phase

- Parent/Teacher mode
- Full cloud backend sync
- Advanced collaborative features
- Full voice tutor pipeline beyond local stubs
- Large multimodal OCR/vision production features
