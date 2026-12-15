---
name: vnoc-tour-review
description: Build a V-NOC tour in this agent workspace, commit it and push it, so the user can pull it and play it in their own workspace later. Use when the user asks for a tour, a walkthrough or a step-by-step explanation of code, and CODER_WORKSPACE_MODE is not "self". Read the vnoc-tour skill first; this skill only adds what differs.
---

# V-NOC tour for the user to review later

The user is not watching this workspace. They will pull your branch and play the tour on the V-NOC canvas in their own workspace.

For pre-implementation logic approval, use `implementation-outline` and its Tree Outline board instead of a tour. For a requested implementation review, read the entry point's Logic Review note if present. Compare the code with the approved rows and point out differences and unchecked decisions. Do not change approvals during a tour.

1. Read the `vnoc-tour` skill and follow it, with the changes below. Skip its "It is on the V-NOC canvas" line, and do not use `vnoc tour where` or `vnoc tour go`, because nobody is reading the tour here.
2. Work in your own worktree (`git-worktrees` skill). A tour of a change you made goes on that change's branch. A tour of existing code gets its own branch from the default branch, named `tour/<slug of the title>`, for example `tour/how-an-order-is-created`.
3. If the project has no `.vnoc/` folder, run `vnoc init --markers off` before `vnoc tour start`, and commit `.vnoc/vnoc.toml` and `.vnoc/.gitignore` with the tour.
4. Finish with `vnoc tour finish <id> --no-ids`. Do not offer IDs, and do not pass on the "ask the user" line about IDs that `finish`, `import` or `pin` may print: the base prompt forbids ID markers in source. If `finish` says the tour is not pinned because files of the tour are not committed, commit them on your branch and run `vnoc tour pin <id>`.
5. Run `vnoc tour share <id>`, which moves the tour to `.vnoc/tours/<id>.jsonl`. Commit that file and push the branch.
6. End with the tour's title, its number of stops and the branch. Tell the user to pull that branch in their workspace, open that checkout as the editor's folder, and run "V-NOC: Open Tour…" from the command palette.

## Keeping a shared tour current

A tour in `.vnoc/tours/` is part of the project. When you change code that a tour covers, bring the tour up to date in the same piece of work, by editing it. Never drop it and write a new one.

1. Run `vnoc tour check`. It names the stops that no longer match the code.
2. A stop whose text or lines are wrong: read the code again with `vnoc code`, then `vnoc tour add <id> <node> --replace <stop> --body-file -`. The stop keeps its id and its place.
3. A new function on the route: `vnoc tour add` puts a new stop last, whatever `--from` says. To put it where it is read, or to move or re-nest any stop, edit the tour as a document: `vnoc tour export <id> > /tmp/tour.json`, change the JSON, then `vnoc tour import /tmp/tour.json --replace <id>`. A stop's `stops` are the stops reached from it, `line` is the line of the call in the parent stop, and each block's `lines` are the file's own line numbers. Stops and blocks keep their ids and text.
4. `import` checks every block against the code as it is now, and is stricter than `check`: when code only moved down a file, `check` still says "fresh", but `import` refuses the old numbers. Shift the `lines` of those stops, and correct each `line`, before importing.
5. Run `vnoc tour check` again, then commit `.vnoc/tours/` with the code change and push.
