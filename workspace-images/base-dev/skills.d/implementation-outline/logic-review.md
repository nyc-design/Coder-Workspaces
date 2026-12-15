# Logic Review

## Attach one Markdown note to the entry point

Read the `vnoc` skill. Run `vnoc status` in the task worktree and verify the root. If the store is missing, use `vnoc init --markers off` only when authorized. Otherwise ask first and show the checklist in chat meanwhile.

Find the entry point and existing notes with `vnoc show <path>::<qualified-name>`. Reuse its Logic Review. If the symbol is unavailable, offer a file attachment instead. For a new review:

```sh
vnoc doc new app/api/session_route.py::start_session --no-marker --title "Start session logic review" --author Coder
```

Edit the returned Markdown body. Preserve the heading and front matter. Version the note and generated metadata with the outline, never under `.vnoc/local/`. Do not create node directories by hand or add source IDs.

## Make the flow scannable

Start the note below its heading with one short **Purpose:** paragraph in plain English. Explain what the user wants, the main business checks and what happens next. Distinguish what the request returns from work that finishes later. Leave field names and method links to the checklist. Keep the paragraph in sync when the flow changes.

State that checks approve logic, not implementation. Trace the application's execution, not just its business rules. Write one short `- [ ]` row per operation or closely related pair. Name the input, where the code reads or writes data, and how the result drives the next step. For example, say “Load the user's arcade by `arcade_id`, then check its Redis channel for a subscriber,” not “Require an online arcade.”

Follow the outline's order. Show branches, side effects, recovery and the returned result where relevant. Do not invent calls or data sources. List unresolved decisions separately below the flow.

Link the detailed outline and named helpers, including stubs. Use Markdown reference links such as `[find_package()]` with definitions like `[find_package()]: ../../../../app/releases.py#L21` at the bottom. Give ambiguous methods distinct labels.

For each target, run `vnoc --json find <name>` and match the exact path and qualified name. Check the definition inside `lines` because a decorator may come first. Compute paths relative to the note and encode spaces. Call trees can miss helpers mentioned only in comments. Verify destinations after edits because `vnoc check` does not validate Markdown links.

## Hand off the review

Give the user the branch and note path. For separate workspaces, share the note and stubs together on the authorized feature branch before waiting. Tell the user:

1. Open the Markdown file and run **Tree Outline: Open Board Preview to the Side**. V-NOC's own viewer drops `#L` fragments.
2. Run **View: Lock Editor Group** in the board group. Click methods to inspect definitions. If the board is unavailable, use a locked Markdown preview and edit boxes in source.
3. Use **File: Save All** after checking rows. From another checkout, share the saved revision or confirm decisions in chat.

Re-read the latest note and reconcile concurrent edits before recording explicit chat approvals as `[x]`.
