# anki-flashcards — user guide

## What it does

You paste study material (a lesson transcript, notes, an article, a doc page) and Claude turns it into Anki flashcards. It spends more cards on topics that matter most and that you know least, writes only from the material you gave it, and saves a `.txt` file that Anki imports in one step, with decks and tags already set.

## Quick start

```
/anki-flashcards
Subject: Spring Boot
Source: M1 – C2 Dependency injection
Mode: exam
Weak: JPA, testing
Strong: REST

<paste the lesson transcript here>
```

You can also skip the slash command and just write "make Anki cards from this" with the material; Claude picks the skill up from the description.

## Inputs

| Input | Required | If you leave it out | Example |
|---|---|---|---|
| Subject | yes | Claude asks for it | `Spring Boot` |
| Material | yes | Claude asks for it | pasted text or an attached file |
| Source | no | Taken from the material's title | `M1 – C2 Dependency injection` |
| Mode | no | `learning` | `exam` |
| Topic weights | no | Topics inferred from the material, all equal | `Persistence 50, Security 30, Web 20` |
| Levels | no | Every topic treated as "unlisted" | `Weak: JPA. Medium: Security. Strong: REST` |
| Code language | no | Whatever the material uses | `Java` |

Only subject and material are required, but weights and levels are what make the deck efficient.

## Weights and levels

- **Weights** say how much a topic matters, for example the percentage of exam questions it gets. Write them as `Topic number` pairs; they don't have to add up to 100.
- **Levels** say how well you know a topic: Strong, Medium or Weak.
- Cards per idea follow *weight × weakness*: an important topic you're weak at gets the most cards; an unimportant topic you're strong at gets none.
- Level also changes the kind of card:
  - **Weak:** one basic fact card first, then decision and compare cards.
  - **Medium:** decision and compare cards only.
  - **Strong:** only "trap" cards about common misconceptions, or nothing.
  - **Unlisted:** a mix of all of the above. Claude lists these topics in its CHECK section so you can give them a level next time.

Keep a note of your weights and levels for a course and paste the same lines into each request, updating levels as you improve.

## Modes

| Mode | Use it when | Card mix |
|---|---|---|
| `exam` | The test gives scenarios and asks you to choose an approach | About 45% decision and compare cards |
| `learning` (default) | You need to know and recall the material itself | About 70% fact and cloze cards |

## Importing into Anki

1. Save the `.txt` file Claude sends.
2. In Anki desktop: **File → Import**, and choose the file.
3. Check the import screen:
   - Field separator: **Tab**.
   - **Allow HTML in fields:** on.
   - Note type, deck and tags come from the file's columns, so you don't need to pick them.
4. Click **Import**. Decks are created as `Subject::Topic`, for example `Spring Boot::Persistence`.

Filter in the browser by tag: `kind::trap`, `src::m1-c2-dependency-injection`, or `spring-boot::persistence`.

## Reviewing tips

- If a card looks wrong during review, **suspend** it rather than editing on the spot, and check it against the material later.
- Items in Claude's **CHECK** list were left out on purpose (ambiguous, possibly outdated, or topics without a level). Confirm them, then ask for cards on just those items.
- Run the skill once per lesson. Smaller batches give better cards than one giant paste.

## Troubleshooting

| Problem | Cause and fix |
|---|---|
| Text lands in the wrong field, or rows are merged | A tab or line break got inside a field, often from copying the file out of chat. Use the sent `.txt` file, not a copy of the code block. |
| Tags like `<b>` show as text | "Allow HTML in fields" was off during import. Delete the notes and import again with it on. |
| Duplicate cards across runs | Keep the same subject and source name for the same lesson, and leave Anki's duplicate check on ("Update existing notes" or "Do not import"). |
| Cards contain facts not in the lesson | Ask Claude to recheck the set against the material; the skill only allows facts stated there. |
