---
paths: ["**/*.java", "**/*.ts", "**/*.tsx"]
---
# Logging

- Levels: ERROR means someone must act; WARN is degraded but handled; INFO is business events; DEBUG is diagnostics.
- Log at boundaries (inbound request, outbound call, state change), not in loops or hot paths.
- Log once: handle the error or rethrow it, never both. Keep the cause and stack trace.
- Say what happened, with the ids needed to find it. Prefer structured fields over string concatenation.
- Carry a correlation or trace id across calls and async boundaries.
- Never log secrets or personal data (OWASP Logging Cheat Sheet).
- Write to stdout as an event stream (12-factor); no log files or rotation in app code.
- No debug prints (`console.log`, `System.out`) in committed code.
