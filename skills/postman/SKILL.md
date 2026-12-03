---
name: postman
description: >
  Generate a Postman collection and one data file of cases that cover every
  input variable of a Java API, controller or route, with the expected status
  for each case. Use when the user runs /postman.
argument-hint: "<controller | route | API folder> [out=postman/<name>] [level=standard|full]"
disable-model-invocation: true
---

# postman

Cover: $ARGUMENTS

Read code only: no IDE, Maven or Gradle, and don't start the app. Don't change source code. **Don't send requests unless I ask.** If the target is missing or matches several controllers, list them and ask.

Result: one request per endpoint, and one row per case in `cases.json`. Scripts in the collection change **one input per row**, so there is never one request per variable.

## 1. Read the endpoint

For each route (Spring `@*Mapping`, `@HttpExchange` servers, JAX-RS `@Path`), follow the code and note `file:line`:

- **Route:** context path, class path + method path, HTTP method, consumes/produces, success status.
- **Inputs:** path, query, header, cookie, form and body. Include inherited and nested fields, lists, maps, enums, generics, `@JsonProperty` names, `@JsonIgnore`, defaults, and custom deserializers. Use the **JSON name**, not the Java one.
- **Validation:** constraints, groups, custom validators (open them), compact constructors and manual checks.
- **Business rules:** conditions in the service that throw or return another status. Follow calls in the repo; a call to another service is *inferred*.
- **Errors:** `@ControllerAdvice`, `@ResponseStatus`, `ProblemDetail`, and the shape of the error body.
- **Security:** filter chain, `@PreAuthorize`, roles, CSRF.

List every input. Each one must appear in the coverage table, even with no cases.

## 2. Choose cases

Start with one **valid** row per endpoint, then change one input at a time:

| Input | Cases |
|---|---|
| required | missing, null; for text also empty and blank |
| optional | missing must succeed |
| length, size, range | at the limit (succeeds), just past it (fails), both ends |
| pattern, email, date, UUID | one wrong format |
| number | wrong type; negative, zero and decimals when they matter |
| enum | each valid value, one unknown value |
| boolean | both values, when the code branches on it |
| list | empty, over the limit, one invalid item |
| id in path or query | not found, wrong format |
| paging and sort | defaults, limits, unknown sort field |
| rule between fields | one row per branch; change the related fields together |
| state | duplicate, already cancelled, conflict |
| security | no token, invalid token, role without access |

`standard` skips cases that repeat the same proof: wrong type once per Java type, and null only where it differs from missing. `full` keeps them all.

**Get the expected status from the code, not from habit.** Check the project's versions and Jackson settings, because defaults differ. Common mistakes:

- Constraints on a body do nothing without `@Valid` or `@Validated`, and nested objects need their own `@Valid`. Expect success and report a **finding**.
- Constraints on path and query parameters need `@Validated` on the class or Spring 6.1+, and the status depends on the handler.
- `@Size`, `@Min`, `@Pattern` and `@Email` accept null. Only `@NotNull`, `@NotBlank` and `@NotEmpty` reject it.
- A missing primitive usually becomes `0` or `false`, so `@NotNull` on it can't fail.
- Jackson 2 by default turns `"5"` into a number, `5` into text, and cuts decimals for integers. Spring Boot ignores unknown fields.
- With Spring Security, a missing token can give 401 or 403, and a write without CSRF token 403.

If the code doesn't prove the status, write your best guess and set `"basis": "inferred: <why>"`.

## 3. Write the files

In `out` (default `postman/<name>/` in the working folder):

**`<name>.postman_collection.json`:** copy `template.postman_collection.json` from this skill's folder. Keep its `event` block exactly as it is. Replace `info.name` and the example `item`s.

- One request per endpoint, named `METHOD /path`. Names are unique, because rows find their request by name.
- The saved request is the valid one, with a real body, so it also works with Send.
- Path parameters as `:id`, with the value in `url.variable`. Optional query parameters that aren't in the valid request stay out; a row can add them.
- Auth as a plain header `Authorization: Bearer {{token}}`, so rows can remove it.
- Variables: `baseUrl` (`http://localhost:<port>`), `token` empty, and ids used by the valid requests. Never write real tokens, passwords or personal data. Use made-up data that passes validation.
- Multipart, binary and streaming endpoints: save the request, skip its body rows, and list them under gaps.

**`cases.json`:** an array. Rows run in order, so put what creates data before what uses it, and deletes last.

| Key | Meaning |
|---|---|
| `request` | exact request name |
| `case` | `<field>: <what>`, unique for the request |
| `in` | `body`, `path`, `query` or `header`; empty for no change |
| `field` | name, or path such as `address.zip` or `items[0].qty` |
| `op` | `set` (default), `remove`, `repeat`, `replace`, `raw` |
| `value` | value to set; for `repeat`, the text |
| `times` | for `repeat`: how many times, to make long text |
| `also` | more changes for the same row: list of `{in, field, op, value}` |
| `status` | expected status: a number, or a list if several are right |
| `contains` | optional text the response must have, such as the field name. Only when the error body shows it |
| `save` | optional `{variable: response path}`, to use as `{{variable}}` in later requests |
| `basis` | `file:line`, or `inferred: <why>` |
| `mine` | `true` on rows I wrote |

`replace` swaps the whole body for `value`; `raw` sends `value` as text (broken JSON). Values that must be new on each run, such as a unique email, use Postman dynamic variables (`{{$guid}}`, `{{$randomEmail}}`) in the saved request.

**`README.md`:** the coverage table (`request | input | in | rules (file:line) | cases | status`), **findings** (missing `@Valid`, constraint that can't fail, input nobody checks, status that looks wrong), **gaps**, and how to run.

If the files already exist, update them: add rows for new inputs, never change rows with `"mine": true`, and list rows whose input is gone instead of deleting them.

## 4. Check

- Both JSON files parse (use Python, Node or `jq`, whichever is installed).
- Every `request` in `cases.json` exists in the collection, and every request has a valid row. A wrong name runs nothing and looks like a pass.
- `request` + `case` is never repeated.
- Every input from step 1 has a row, or a reason in the coverage table.

Then reply with: the path, `endpoints / inputs / rows / inferred rows`, findings, gaps, and how to run:

- **Postman:** Import the collection, set `baseUrl` and `token`, Run collection, choose `cases.json`. Iterations follow the rows.
- **Terminal, if newman is installed:** `newman run <name>.postman_collection.json -d cases.json --env-var token=<token>`. The number of assertions should be at least the number of rows.

Warn me that rows write data: run them only on a local or test environment. If I send back the failed rows, decide for each one whether the case or the API is wrong, with evidence. Don't change a status only to make it pass.
