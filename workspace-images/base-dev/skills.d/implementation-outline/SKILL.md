---
name: implementation-outline
description: Prepare detailed step comments and a linked Logic Review checklist before implementing or substantially rewriting a non-trivial function, endpoint or handler. Use also when asked for an outline, logic checklist, steps or a procedure first.
---

# Implementation outline

Use this process for functions with several steps, branches or side effects. Skip trivial accessors, pass-through wrappers and mechanical edits.

## Prepare the outline

1. Use the LikeC4 sequence detail view if available (see `likec4-modeling`). Otherwise derive the flow from requirements and surrounding code.
2. Write the signature, docstring and step comments in place. Stub missing helpers and outline related functions together. Write only the placeholder needed to parse, not the implementation.
3. When preparing or revising an outline, **read [logic-review.md](logic-review.md)** and produce one linked checklist per request flow. Present the checklist first, with the detailed comments available through its links. Consult [examples.md](examples.md) only if you need a worked example.
4. Resolve open decisions and wait for the user's agreement on the whole flow. A check approves proposed logic, not implementation. Record only the user's approvals. Partial approval does not authorize coding.

For an unattended run where nobody can answer, include the checklist and outline in the PR for review after implementation. Leave unapproved rows unchecked. Do not guess at blocking decisions.

## Write durable comments

Write each step as one unnumbered, unwrapped comment line inside the function. Leave a blank line between steps. Use a full sentence and familiar names. Explain the input, rule, outcome and failure behavior where relevant. Say why the step matters rather than paraphrasing code. Keep the detail here even when the checklist is short.

Follow the base prompt for docstrings. Keep each paragraph on one line. Keep steps out of docstrings and checkboxes out of source.

## Track agreement and implementation

Keep one TodoForge marker directly above the function, before any decorators. Change only the stage word, as in `# OUTLINED: import_playlist`. If the function has a task on a Backlog.md board, update the task at the same time.

- `STUB` means the signature exists but the user has not agreed to the outline, even if all comments are written.
- `OUTLINED` means the user agreed and implementation is unfinished. Set it on agreement unless the project reserves the change for the user.
- `IMPLEMENTED` means code is in place under every step and checks pass.
- `REVIEWED` means the user reviewed the implementation. Set it only on their explicit instruction. If you change reviewed code, return it to `IMPLEMENTED` and tell the user.

For an approved outline, implement each step directly beneath its original comment. Before finishing, refresh the checklist's reference links against the current definitions, run `vnoc check` and the project's checks, and report any departures from the agreement. Keep the note for later review. A tour is not required for logic approval.

## Change an agreed outline

Never silently reword agreed comments. Name any step added, removed, reordered or reworded and explain why. If behavior changes, update the outline and checklist together, reopen only affected decisions and wait for renewed agreement before coding them. Preserve all other approvals. A line shift alone changes only the reference definitions, not approvals.
