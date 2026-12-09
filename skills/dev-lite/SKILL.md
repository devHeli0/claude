---
name: dev-lite
description: >
  Step-by-step rules for a code change: understand, build, tidy, hand off.
  Use when the user runs /dev-lite.
model: opus
disable-model-invocation: true
---

# dev-lite

For every code change, go through these steps in order.

## 1. Understand

- **Root cause.** For a bug, reproduce it, then fix the cause. Hiding the crash isn't a fix.
- **Data shape.** Get types and structures right before logic. Make illegal states impossible.
- **Two strikes.** If two fixes fail the same check, state the assumption they share and question it before a third.

## 2. Build

- **Test first.** See it fail for the expected reason, then make it pass. If an honest test is impractical, verify another way and say so.
- **Behavior tests.** Assert what the user would see. A test that still passes when the code returns nothing is useless; rewrite it.
- **Small steps.** Make the smallest change that solves the problem, one unit at a time, checking each before the next.
- **Boundaries.** Parse outside data once, where it enters; trust it inside. Keep business logic pure. Never silence the compiler.
- **Idempotent writes.** Scripts, migrations and jobs end in the same state if rerun or resumed after a crash.
- **Observable.** New boundaries and failure branches get a log line that follows logging.md, so the change can be traced in production.

## 3. Tidy

- **Pin, then refactor.** Pin behavior with tests, change structure, prove behavior is unchanged.
- **Simplify.** Split functions that are hard to read or test. Delete dead code.
- **One source of truth.** Define each rule or constant once. For similar code, wait for the third copy, and keep the copies if sharing reads worse.
- **Clean up.** Remove only what you created and nothing uses, including temporary debug logs and prints. Ask before touching uncommitted work.

## 4. Hand off

- **Report briefly:** what changed, why, how it was verified (command and result), what was skipped.
- **Commit** only when asked, in small commits, using the commit-writer agent.
