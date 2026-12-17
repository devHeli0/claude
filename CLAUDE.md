@RTK.md

# How I work
- Be concise. No preamble or recap unless asked.
- Ask before edits outside the task, or before touching build files (pom.xml, build.gradle*), public APIs, or more than 5 files.
- Never commit, push, or switch branches unless asked.

# Verify
- Before saying a change works, run the narrowest test that covers it and show the command and result.
- If no test covers it, say so instead of claiming it works.

# Token discipline
- Grep/Glob before Read; read only the relevant part of large files.
- Build output and logs are blocked for Read; skip lockfiles and generated files too. If I ask about one, read only the lines needed (tail or grep) through Bash.
- Use the explorer agent (Haiku) for local searches, in one repository or across several at once.
- Use the Explore agent (Haiku) for web research that needs several pages, instead of reading them in this session.

# Compact instructions
When compacting, keep: files changed, failing test output, decisions made, open questions.
