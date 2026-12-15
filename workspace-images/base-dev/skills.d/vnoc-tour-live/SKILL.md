---
name: vnoc-tour-live
description: Give the user a live V-NOC tour in their own workspace, which they attached to this chat and watch on the V-NOC canvas while you write it. Use when the user asks for a tour, a walkthrough or a step-by-step explanation of code, and CODER_WORKSPACE_MODE is "self". Read the vnoc-tour skill first; this skill only adds what differs.
---

# Live V-NOC tour in the user's workspace

The user has this workspace open in their editor. Each stop appears on their V-NOC canvas as you add it.

For pre-implementation logic approval, use `implementation-outline` and its Tree Outline board instead of a tour. For a requested implementation review, read the entry point's Logic Review note if present. Compare the code with the approved rows and point out differences and unchecked decisions. Do not change approvals during a tour.

1. Read the `vnoc-tour` skill and follow it, with the changes below.
2. Run every `vnoc` command from the folder the user's editor has open, which is the repository's main checkout at `/workspaces/<repo>`, not from a worktree. The canvas only shows tours of that folder. A tour changes no code, so this does not break the worktree rule, but do not edit code there. If you cannot tell which folder is open, ask.
3. If the project has no `.vnoc/` folder, run `vnoc init --markers off` before `vnoc tour start`, and tell the user it created `.vnoc/`.
4. Finish with `vnoc tour finish <id> --no-ids --no-commit`. Do not offer IDs, and do not commit in the user's checkout to pin the tour.
5. When the user says "this", "here" or "explain that more", run `vnoc tour where` and answer about that step. When they ask to be taken somewhere, use `vnoc tour go`.
6. To bring a tour up to date or change the order of its stops, follow "Keeping a shared tour current" in the `vnoc-tour-review` skill, without its commit step.
7. The tour stays private (`.vnoc/local/tours/`). Share it only if the user asks: run `vnoc tour share <id>`, which moves it to `.vnoc/tours/<id>.jsonl` in their checkout, and ask which branch to commit it on before committing.
