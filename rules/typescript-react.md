---
paths: ["**/*.ts", "**/*.tsx"]
---
- Strict TypeScript, no `any`.
- Log through the project's logger, not `console`. See logging.md.
- Functional components and hooks.
- Respect package boundaries in pnpm monorepos (domain stays pure, ui stays generic).
- Use the package manager of the existing lockfile; pnpm for new projects.
- Verify with the project's typecheck script and the narrowest test file, using the scripts in `package.json`.
