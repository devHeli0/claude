---
name: dev-lite
description: >
  Reduced principles for code changes: make it work, make it right, follow
  practice. Use when the user runs /dev-lite or asks for dev-lite.
model: opus
disable-model-invocation: true
---

# dev-lite

For every code change, go in this order. Use the explorer agent for broad searches.

## 1. Make it Work

- **Root cause.** For a bug, reproduce it, then fix the cause. Hiding the crash isn't a fix.
- **Data shape first.** Get types and structures right before logic. Make illegal states impossible.
- **Test first.** See the test fail for the expected reason, then make it pass. Use the unit-test skill if available. If an honest test is impractical, verify another way and say so.
- **Behavior tests.** Check what the user would see. Delete any test that passes when every function returns nothing.
- **Smallest edit.** Ship the smallest change that solves the problem.
- **Boundaries.** Parse outside data once, where it enters; trust it inside. Keep business logic pure. Never silence the compiler.
- **Idempotent writes.** Scripts, migrations and jobs end in the same state if rerun or resumed after a crash.
- **Two strikes.** If two fixes fail the same check, state the assumption they share and question it before a third.

## 2. Make it Right

- **Small units.** Check each one before starting the next.
- **Pin, then refactor.** Pin behavior with tests, change structure, prove behavior is unchanged.
- **Simplify.** Split functions that are hard to read or test. Delete dead code.
- **One source of truth.** Define each rule or constant once. For similar code, wait for the third copy, and keep the copies if sharing reads worse.

## 3. Practice

- **Guard context.** Send bulky searches and outputs to a subagent; keep the summary.
- **Clean up.** Remove only what you created and nothing uses. Ask before touching uncommitted work.
- **Commit only when asked,** in small commits. Use the commit-writer agent if available.
- **Report briefly:** what changed, why, how it was verified, what was skipped.
