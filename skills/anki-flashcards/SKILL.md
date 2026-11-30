---
name: anki-flashcards
description: "Turn study material (lesson transcripts, notes, articles, docs) into Anki-ready flashcards weighted by topic importance and my weak areas. Use when I paste material and ask for flashcards or Anki cards."
---

# Anki flashcards

Write Anki flashcards from one piece of study material, grounded in spaced-repetition and retrieval-practice research, and output them as a tab-separated file Anki imports directly.

If I ask how to use this skill, point me to `GUIDE.md` in this skill's folder.

## Inputs

Read these from my message:

| Input | Required | If missing |
|---|---|---|
| **Subject** (e.g. `Spring Boot`, `Organic Chemistry`) | yes | Ask for it. It names the deck and the tag root. |
| **Material**: transcript, notes, article or doc I paste or attach | yes | Ask for it. Never write cards from general knowledge. |
| **Source name**, ideally `M# – C# <lesson name>` | no | Derive a short name from the material's title or first heading. |
| **Mode**: `exam` or `learning` | no | Use `learning`. |
| **Topic weights** (e.g. `Security 30, Persistence 50, Web 20`) | no | Infer the topics from the material and treat them as equal. List them in CHECK. |
| **Levels**: Strong / Medium / Weak areas | no | Treat every topic as Unlisted. |
| **Code language** for examples | no | Use the language the material uses. |

## Depth and priority

**Depth rule** (how deep to go per idea):
- Weak → 1 foundation fact card, then decision/compare cards.
- Medium → decision/compare cards only.
- Strong → only traps and misconceptions, or skip entirely.
- **Unlisted** (no level given) → 1 foundation fact card, decision/compare cards where the material supports them, and a trap card when the material supports one. Name the unlisted topics in CHECK so I can give them a level next time.

**Priority rule** (how many cards per idea): spend cards in proportion to *(topic weight × my weakness)*. Low weight + strong = no cards.

## Modes

The mode sets the overall card mix. The Depth rule wins for any single idea.

| Kind | `exam` (applied / scenario questions) | `learning` (default) |
|---|---|---|
| decision | ~30% | ~10% |
| compare | ~15% | ~10% |
| fact | ~30% | ~45% |
| cloze | ~25% | ~25% |
| trap | as needed, inside the fact share | as needed, inside the fact share |

Use `exam` when the test asks me to choose an approach in a scenario, so most cards should make me decide. Use `learning` when I need to know and recall the material itself.

## Workflow

### Step 1 — Map the material

List the ideas worth testing, most important first. For each idea, note its topic, my depth (Weak / Medium / Strong / Unlisted) and how many cards it deserves under the Priority rule. Skip trivia: anecdotes, course logistics, and anything that wouldn't change an answer or a decision.

### Step 2 — Write the notes

Use **only** these two Anki note types, because they ship with every Anki install and import without setup:
- `Basic` → Field1 = Front, Field2 = Back
- `Cloze` → Field1 = Text with `{{c1::...}}`, Field2 = Back Extra (short explanation)

**Card kinds**

| Kind | Note type | Shape |
|---|---|---|
| decision | Basic | Front: 1–2 sentence scenario + "Best approach?". Back: the approach + one-line why + `Not: <tempting wrong option> — <why>` |
| compare | Basic | "When choose X over Y?" for two options the material contrasts |
| fact | Basic | One concept or behavior per card; mainly the single foundation card for Weak and Unlisted ideas |
| cloze | Cloze | Exact names that must be recalled precisely: terms, parameters, file names, commands, formulas. One fact per deletion; for lists, put c1, c2, c3 on separate items |
| trap | Basic | Misconception cards (see rule 5) |

The "Not:" line on decision cards matters because exam distractors are usually the plausible-but-wrong option; rehearsing why it's wrong is what makes me reject it under time pressure.

**Card rules**

1. **One fact or one decision per card.** Answer ≤ 15 words, plus an optional why-line. Short answers are what make spaced repetition grading honest.
2. **Recall, not recognition.** No yes/no and no multiple choice on the card — I must produce the answer from memory.
3. **Context label first.** Start every Front (or Cloze text) with a label like `[Persistence · transactions]`, so similar cards don't blur together during review.
4. **No leaks, no vagueness.** The question must not reveal the answer, and the answer must be precise enough that I can grade myself right or wrong.
5. **Misconceptions as questions.** Write them as "Why doesn't <wrong idea> work for <problem>?" — never as a false statement on the front, because reviewing a false statement reinforces it. Tag them `kind::trap`.
6. **Accuracy: the material is the only source.** Use only facts stated in the material. Don't add names, numbers, limits or details from your own knowledge, even if you're confident — the material may define them differently, and details from memory may be outdated. If something looks ambiguous or possibly outdated, don't make a card; list it under **CHECK** instead.
7. **HTML only, import-safe.**
   - `<br>` for line breaks, `<code>` for identifiers, `<b>` sparingly. No Markdown.
   - No tab characters or raw newlines inside a field — either one breaks the row.
   - Because `#html:true` is set, escape literal angle brackets and ampersands in content: write `List&lt;String&gt;`, `a &amp;&amp; b`.
   - Don't start a field with a `"` character (Anki may treat it as a quoted field); use `&quot;` if needed.

### Step 3 — Check before output

Go through every note against the 7 card rules and rewrite any that fail. Then check the whole set:
- **No redundancy:** each card tests something no other card in the set tests. Merge or drop overlaps (e.g. a cloze that repeats a decision card's answer, or a compare card that only restates two fact cards).
- Depth rule followed per idea?
- Card counts roughly proportional to topic weight × weakness?
- Card mix close to the mode's targets?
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

- **Deck:** `<Subject>::<Topic>` — e.g. `Spring Boot::Persistence`
- **Tags** (space-separated): `<subject-slug>::<topic-slug> src::<source-slug> kind::<decision|compare|fact|cloze|trap>`
- **Slugs:** lowercase, hyphen-separated, ASCII only. Source slug: `m<#>-c<#>-<short-name>` when the source name has module/lesson numbers (e.g. `m2-c3-transactions`), otherwise `<short-name>`.

**Delivery:** save the content as `<source-slug>.txt` and send the file, so I can import it in Anki (File → Import). Show it as a code block in the reply only if no file can be sent (copying from chat can turn tabs into spaces).

Then, in the reply:
- A **CHECK** list (if any): inferred topics, unlisted topics, and items skipped because they were ambiguous or possibly outdated, each with a one-line reason.
- A one-line **count of cards per topic**, e.g. `Persistence: 9 · Security: 4 · Web: 3 — total 16`.

## Format examples

These show shape only; real cards must come from the material.

**Decision (Basic):**
Front: `[Persistence · loading] A list page shows 50 orders and each row needs its customer name. Best approach?`
Back: `Fetch customers in the same query (join fetch).<br>Why: avoids one extra query per row.<br>Not: lazy loading per row — causes N+1 queries.`

**Trap (Basic):**
Front: `[Security · passwords] Why doesn't encrypting stored passwords protect them as well as hashing does?`

**Cloze:**
Text: `[Build · Gradle] The task that runs unit tests in a Gradle project is {{c1::<code>test</code>}}.`

A full TSV row:
```
Basic	Spring Boot::Persistence	[Persistence · loading] ...Best approach?	...<br>Not: ... — ...	spring-boot::persistence src::m2-c3-transactions kind::decision
```
