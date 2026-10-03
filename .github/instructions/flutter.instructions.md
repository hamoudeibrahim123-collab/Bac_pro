---
applyTo: "lib/**/*.dart,test/**/*.dart"
---

# Flutter-specific rules

- Keep presentation thin; business rules and persistence belong behind service/repository boundaries.
- Preserve Riverpod, Drift, GoRouter, and the existing feature-first architecture.
- Treat async flows as loading, success, empty, error, retry, cancellation, and stale-state cases.
- Protect against disposed widgets, lifecycle races, duplicate submissions, and stale writes.
- Arabic RTL is a product invariant. Use logical start/end APIs and responsive phone-first layouts.
- Consider accessibility, localization, focus/keyboard behavior, semantics, and dynamic text.
- Never manually edit generated Drift files.
- Persistent schema changes require the proper Drift migration path and tests.
- Inspect callers and affected services/repositories before introducing abstractions.
- Validate changed Dart files with formatting, flutter analyze, and relevant tests.
