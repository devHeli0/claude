---
name: trace
description: >
  Map everything about one Java symbol (class, constant, method, topic, path,
  table, config key) across many repos, end to end, with evidence.
  Use when the user runs /trace.
argument-hint: "<symbol> [depth=4] [direction=both|up|down]"
disable-model-invocation: true
allowed-tools: Bash(bash "${CLAUDE_SKILL_DIR}/trace.sh" *)
---

# trace

Trace: $ARGUMENTS

Defaults: depth 4 hops between repos, both directions (up = who reaches it, down = what it reaches).
Read-only: never edit, build, run or check out anything in the repos. No IDE, Maven or Gradle.

## Tool

Run `bash "${CLAUDE_SKILL_DIR}/trace.sh" <command>` from the working folder. It stores **every** hit and prints a summary, so don't repeat its searches with Grep, don't Read whole files, and don't start subagents (one exception, in section 4).

| Command | Use |
|---|---|
| `init` | repos, branch, commit, uncommitted files |
| `find <label> <regex> [<label> <regex> ...]` | search all repos and text files; put all the strings you already know in one call |
| `list [label=] [repo=] [kind=] [path=]` | hits one by one |
| `edges [label=] [repo=] [path=]` | endpoints, clients, listeners, producers, tables and config in the files with hits |
| `show <repo/path:line> ...` | the enclosing method and class header; several per call |
| `table` | all hits as Markdown |

Grouped lines (`30x`) and kinds kept out of the summary (import, comment, test, docs) are stored: use `list` when they matter. If output ends with "more lines not shown", narrow it with filters; don't skip it. Kind and the method in brackets are hints. If the script can't run, use `git grep -nIE` per repo and count hits before reading.

## 1. Pin the symbol

`init`, then `find` the simple name. Write its full name (package + class + member), value if it's a constant, supertypes, implementations and annotations. If several declarations match, list them and ask. If there is only one repo, ask where the others are. Never search a common name (`id`, `STATUS`, `get`) alone: add the class or a call form.

## 2. Direct uses

Search:

- The simple name. Same-package and wildcard imports never name it, so reject a hit only when its imports or package resolve to another class.
- For constants, the **literal value** too: a literal match is *inferred*.
- Implementations and overridden supertype methods.
- Config and reflection: class name as a string, XML, `META-INF`, SpEL, bean names.

## 3. Hop between repos

Run `edges` on the hits, then go up to the entry point (controller, listener, scheduler, `main`) and down to the outputs. Each output is a string for the next `find`:

| Link | From | To |
|---|---|---|
| Library | `groupId` + `artifactId` + version in any build file | repo that publishes it; repos that import its package |
| HTTP | `@*Mapping`, `@Path`, OpenAPI | `RestClient`, `WebClient`, `RestTemplate`, Feign, `@HttpExchange` |
| Messaging | topic, queue, exchange or routing key sent | listeners, stream bindings |
| Database | `@Table`, `@Column`, SQL, migrations | same table or column |
| Config | key in YAML, properties, env, Helm | `@Value`, `@ConfigurationProperties`, `Environment` |
| Contract | DTO and JSON names, Avro, Proto, JSON Schema | same names |
| Cache, files, jobs | cache name, bucket, path, job name | same string |

Strings rarely match whole:

- **HTTP paths:** join class and method paths, drop the base path and `{variables}`, search the fixed segments.
- **Placeholders:** resolve `${orders.topic}` in every profile. YAML is nested, so search the last key (`topic:`) and check its parents. Also `ORDERS_TOPIC`, kebab-case and camelCase.
- **Built strings** (`prefix + ".orders"`): search the fixed part; *inferred*.
- **Wrappers:** if a hit is in your own helper, search its callers too. `edges` only knows common frameworks, so use `show` when a file with hits has no edges.

Queue new strings, skip searched ones, and stop at the depth limit, at an **external** node (referenced, but no repo here), or when nothing new appears. Say which.

## 4. Confidence

- **Confirmed:** both ends seen with `show`, and the strings or types match. A search line alone isn't proof. Equal grouped lines need one `show` per repo; say so in the report.
- **Inferred:** one end seen, or matched by literal, name or a built string.
- **Unknown:** reflection, dynamic values, external node, several possible implementations.

**Very large traces only:** if more than about 40 methods still need `show` after grouping equal lines, check them with up to 4 parallel `general-purpose` agents (not `explorer`, which can't run the script). Searching and hops stay here.

- Split by group of links, not by repo, so one agent sees both ends of a link.
- Give each one the working folder, the full script path, the exact `repo/path:line` places and the strings to match. It only runs `show`.
- It returns one line per link: `from repo/path:line -> to repo/path:line | string | confirmed, not confirmed or unsure | reason`. No code.
- Check that every link came back. `show` the unsure and missing ones yourself, plus 3 confirmed ones per agent; if any of those is wrong, recheck all of that agent's links.

State when they apply:

- `static final` primitives and strings are copied into the classes that use them. A service keeps the **old value until it's rebuilt**, so compare the library version each repo uses.
- Static search shows what can run, not what does run. Only runtime traces or logs prove that.
- Not searched: files ignored by git (generated sources), lock and minified files, secrets. List what matters under Gaps.

## 5. Report

Write in the language I used. Save as `trace-<symbol>.md` in the working folder if it isn't itself a repo; otherwise ask where.

1. **Answer:** what it is, where it's defined, and the flow in 3-6 sentences.
2. **Diagram:** Mermaid `flowchart LR`, one subgraph per repo. Solid arrows confirmed, dotted inferred; label the link type.
3. **Links:** `# | from repo:file:line | link (type + string) | to repo:file:line | confidence`.
4. **Change impact:** what breaks or needs a rebuild, in deploy order.
5. **Rejected hits:** same name, other class.
6. **Gaps:** unknowns, external nodes, limits reached, and how to settle each.
7. **Snapshot** (from `init`) and **All uses**. Don't type the uses: write sections 1-6, then run `table >> trace-<symbol>.md`.

Every claim needs a `repo/path:line`; without evidence it goes under Gaps. Reply with the path and a 5-line summary; don't repeat the report.
