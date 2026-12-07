---
name: vnoc-tour-review
description: Build a V-NOC tour in this agent workspace, commit it and push it, so the user can pull it and play it in their own workspace later. Use when the user asks for a tour, a walkthrough or a step-by-step explanation of code, and CODER_WORKSPACE_MODE is not "self". Read the vnoc-tour skill first; this skill only adds what differs.
---

# V-NOC tour for the user to review later

The user is not watching this workspace. They will pull your branch and play the tour on the V-NOC canvas in their own workspace.

1. Read the `vnoc-tour` skill and follow it, with the changes below. Skip its "It is on the V-NOC canvas" line, and do not use `vnoc tour where` or `vnoc tour go`, because nobody is reading the tour here.
2. Work in your own worktree (`git-worktrees` skill). A tour of a change you made goes on that change's branch. A tour of existing code gets its own branch from the default branch, named `tour/<slug of the title>`, for example `tour/how-an-order-is-created`.
3. If the project has no `.vnoc/` folder, run `vnoc init --markers off` before `vnoc tour start`, and commit `.vnoc/vnoc.toml` and `.vnoc/.gitignore` with the tour.
4. Finish with `vnoc tour finish <id> --no-ids`. Do not offer IDs. If `finish` says the tour is not pinned because files of the tour are not committed, commit them on your branch and run `vnoc tour pin <id>`.
5. Run `vnoc tour share <id>`, which moves the tour to `.vnoc/tours/<id>.jsonl`. Commit that file and push the branch.
6. End with the tour's title, its number of stops and the branch. Tell the user to pull that branch in their workspace and open the tour from V-NOC's tour list.
