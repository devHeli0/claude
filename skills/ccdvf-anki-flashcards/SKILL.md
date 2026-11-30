---
name: "ccdvf-anki-flashcards"
description: "Turn a CCDV-F prep-course lesson (transcript or notes) into Anki-ready flashcards weighted by the exam blueprint and my weak areas. Use whenever I paste lesson material for the Claude Certified Developer exam or ask for CCDV-F cards."
---

# CCDV-F Anki flashcards

Write Anki flashcards from one lesson of the "Claude Certified Developer – Foundations Prep Course", grounded in spaced-repetition and retrieval-practice research, and output them as a tab-separated file Anki imports directly.

## Why the cards look the way they do

The exam (CCDV-F) has 53 scenario-based multiple-choice / multiple-response items that test **applied decisions and tradeoffs**, not definitions. So most cards should make me *choose* something in a scenario, and fact cards exist mainly to give me the foundation needed for those decisions. Review time is limited (the exam is about two weeks away), so every card must earn its place: cards go where the blueprint weight is high and my knowledge is weak.

## Inputs

Each run needs:
- **Lesson name**, ideally in the form `M# – C# <lesson name>` (e.g. `M2 – C3 Prompt caching`). It drives the source tag.
- **Material**: the lesson transcript or notes I paste or attach. If none is given, ask for it; never write cards from general knowledge.

If my message states different skill levels than the profile below, use the ones in my message for that run.

## About me

> **Example profile.** These are the author's own levels, kept as a sample. If you copy this skill, replace them with yours.

- Software developer (TypeScript / Node.js / React). When the material shows both Python and TypeScript SDK names or examples, use the TypeScript ones.
- My level per area (edit this list as I improve):
  - **Strong:** REST, JSON, async, git, code review
  - **Medium:** prompt engineering, Claude Code
  - **Weak:** Agent SDK, MCP servers, Skills, hooks, evals, caching, batch API

**Depth rule** (how deep to go per idea):
- Weak → 1 foundation fact card, then decision/compare cards.
- Medium → decision/compare cards only.
- Strong → only traps and misconceptions, or skip entirely.
- **Unlisted area** (not in any list above) → cards at every level: 1 foundation fact card, decision/compare cards, and a trap card when the material supports one. Name the unlisted areas in CHECK so I can add them to my lists.

**Priority rule** (how many cards per idea): spend cards in proportion to *(blueprint weight × my weakness)*. Low weight + strong = no cards.

## Exam blueprint

Used for priority, deck names and tags. Skill slugs (in parentheses after each weight) are used in tags.

| Domain | Weight | Skills (weight %) |
|---|---|---|
| D1 Agents and Workflows | 14.7% | agent-architecture 4.5, agent-construction 5.3, agent-patterns 4.9 |
| D2 Applications and Integration | 33.1% | requirements 3.4, systems-lifecycle 2.8, api-mechanics 6.8, swe-foundations 7.4, app-design 8.6, config-management 4.1 |
| D3 Claude Code | 3.1% | claude-code-operation 3.1 |
| D4 Eval, Testing, Debugging | 2.6% | debugging 2.6 |
| D5 Model Selection and Optimization | 16.8% | llm-fundamentals 5.2, technical-fundamentals 6.1, model-selection 2.7, cost-tokens 2.8 |
| D6 Prompt and Context Engineering | 11.0% | context-engineering 3.8, prompt-engineering 4.6, output-handling 2.6 |
| D7 Security and Safety | 8.1% | app-security 3.2, guardrails 2.3, hooks 1.0, secrets-keys 1.6 |
| D8 Tools and MCPs | 10.6% | tool-implementation 4.4, mcp-servers 2.1, agentic-customization 4.1 |

## Workflow

### Step 1 — Map the lesson to the blueprint

List the ideas in the lesson worth testing, most exam-relevant first. For each idea, note its blueprint skill, my depth (Weak / Medium / Strong / Unlisted) and how many cards it deserves under the Priority rule. Skip trivia: anecdotes, course logistics, and anything that wouldn't change a decision on the exam.

### Step 2 — Write the notes

Use **only** these two Anki note types, because they ship with every Anki install and import without setup:
- `Basic` → Field1 = Front, Field2 = Back
- `Cloze` → Field1 = Text with `{{c1::...}}`, Field2 = Back Extra (short explanation)

**Card kinds** (overall target mix; the Depth rule wins for any single idea):

| Kind | Target | Note type | Shape |
|---|---|---|---|
| decision | ~30% | Basic | Front: 1–2 sentence scenario + "Best approach?". Back: the approach + one-line why + `Not: <tempting wrong option> — <why>` |
| compare | ~15% | Basic | "When choose X over Y?" — e.g. workflow vs agent, batch vs realtime, Opus / Sonnet / Haiku, built-in vs custom tools vs Skills vs MCP, client- vs server-side tools |
| fact | ~30% | Basic | One concept or behavior per card; mainly the single foundation card for Weak and Unlisted ideas |
| cloze | ~25% | Cloze | Exact names that must be recalled precisely: API parameters, file names (`CLAUDE.md`, `settings.json`), slash commands, MCP transports. One fact per deletion; for lists, put c1, c2, c3 on separate items |
| trap | as needed | Basic | Misconception cards (see rule 5); count them inside the fact share |

The "Not:" line on decision cards matters because exam distractors are usually the plausible-but-wrong option; rehearsing why it's wrong is what makes me reject it under time pressure.

**Card rules**

1. **One fact or one decision per card.** Answer ≤ 15 words, plus an optional why-line. Short answers are what make spaced repetition grading honest.
2. **Recall, not recognition.** No yes/no and no multiple choice on the card — I must produce the answer from memory.
3. **Context label first.** Start every Front (or Cloze text) with a label like `[API · batch]` or `[Security · injection]`, so similar cards don't blur together during review.
4. **No leaks, no vagueness.** The question must not reveal the answer, and the answer must be precise enough that I can grade myself right or wrong.
5. **Misconceptions as questions.** Write them as "Why doesn't <wrong idea> work for <problem>?" — never as a false statement on the front, because reviewing a false statement reinforces it. Tag them `kind::trap`.
6. **Accuracy: the material is the only source.** Use only facts stated in the lesson. Don't add model names, prices, limits or API details from your own knowledge, even if you're confident — the exam tests the course's version, and details from memory may be outdated. If something looks ambiguous or possibly outdated, don't make a card; list it under **CHECK** instead.
7. **HTML only, import-safe.**
   - `<br>` for line breaks, `<code>` for identifiers, `<b>` sparingly. No Markdown.
   - No tab characters or raw newlines inside a field — either one breaks the row.
   - Because `#html:true` is set, escape literal angle brackets and ampersands in content: write `Array&lt;string&gt;`, `a &amp;&amp; b`.
   - Don't start a field with a `"` character (Anki may treat it as a quoted field); use `&quot;` if needed.

### Step 3 — Check before output

Go through every note against the 7 card rules and rewrite any that fail. Then check the whole set:
- **No redundancy:** each card tests something no other card in the set tests. Merge or drop overlaps (e.g. a cloze that repeats a decision card's answer, or a compare card that only restates two fact cards).
- Depth rule followed per idea?
- Card counts roughly proportional to blueprint weight × weakness?
- Every row has exactly 5 tab-separated columns?

## Output

The import file content:

```
#separator:tab
#html:true
#notetype column:1
#deck column:2
#tags column:5
<NoteType>	<Deck>	<Field1>	<Field2>	<tags>
```

- **Deck:** `CCDV-F::D<n> <Domain name>` — e.g. `CCDV-F::D2 Applications and Integration`
- **Tags** (space-separated): `ccdv-f::d<n>::<skill> src::<lesson-slug> kind::<decision|compare|fact|cloze|trap>`
- **Lesson slug:** `m<#>-c<#>-<short-name>`, e.g. `m2-c3-prompt-caching`. If the lesson has no C# number, use `m<#>-<short-name>`.

**Delivery:** save the content as `<lesson-slug>.txt` and send the file, so I can import it in Anki (File → Import). Show it as a code block in the reply only if no file can be sent (copying from chat can turn tabs into spaces).

Then, in the reply:
- A **CHECK** list (if any): unlisted areas, and items skipped because they were ambiguous or possibly outdated, each with a one-line reason.
- A one-line **count of cards per domain**, e.g. `D2: 9 · D5: 4 · D8: 3 — total 16`.

## Format examples

These show shape only; real cards must come from the lesson material.

**Decision (Basic):**
Front: `[App design · workflow vs agent] Steps are fixed and known in advance; you need predictable cost and latency. Best approach?`
Back: `A workflow (fixed sequence of LLM calls).<br>Why: no need for model-driven control flow.<br>Not: an agent — adds unpredictability with no benefit here.`

**Trap (Basic):**
Front: `[Security · injection] Why doesn't telling the model to ignore instructions inside documents solve prompt injection?`

**Cloze:**
Text: `[Claude Code · config] Project-level instructions for Claude Code live in {{c1::<code>CLAUDE.md</code>}}.`

A full TSV row:
```
Basic	CCDV-F::D1 Agents and Workflows	[Agents · patterns] ...Best approach?	...<br>Not: ... — ...	ccdv-f::d1::agent-patterns src::m1-c2-agent-patterns kind::decision
```