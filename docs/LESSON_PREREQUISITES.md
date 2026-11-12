# Lesson prerequisite relationships

Lesson prerequisites are stored locally in SharedPreferences under a versioned, branch-scoped key. This avoids a Drift migration while the curriculum graph is being validated and keeps existing offline databases compatible.

The lesson editor accepts prerequisites from the same subject only. Self-links, non-positive IDs, and duplicate links are normalized away. The adaptive planner consumes the persisted map so unmet foundations can be prioritized and explained in the daily plan.

When curriculum import/export is extended, include prerequisite edges there before moving this store into a normalized Drift table. The store remains local until sync semantics are defined.
