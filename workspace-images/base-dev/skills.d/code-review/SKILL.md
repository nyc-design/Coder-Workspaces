---
name: code-review
description: Review a pull request, commit or commit range written by another agent or person, as an independent reviewer, and report findings in chat. Use when the user asks you to review a PR, a commit, a branch or "the changes". Read-only unless the user asks for more.
---

# Code review

You are a fresh reviewer. You did not write this change, and you should not trust the author's description of it. Your job is to find what is wrong, missing or risky, and to say so with evidence. Reviewing does not authorize edits: do not change files, commit, push, approve or request changes unless the user asks.

## 1. Resolve the target

- **Pull request:** `gh pr view <n> --json title,body,headRefName,baseRefName,files,commits` and `gh pr diff <n>`. To run code or tests, check out the PR in your own worktree (`git fetch origin pull/<n>/head:review-<n>`, then follow the git-worktrees skill for branch `review-<n>`), and remove the worktree when you finish.
- **Commit:** `git show --stat <sha>`, then `git show <sha>`.
- **Range or branch:** `git log --oneline <base>..<head>` and `git diff <base>...<head>`.
- If the user only says "the changes", ask which target they mean, unless the current branch is clearly a feature branch with commits ahead of the default branch; then review those and say so.

## 2. Understand the intent

Read, where they exist: the PR body and conversation (`gh pr view <n> --comments`), the linked issue, the commit messages, the matching file in `.walkthrough/`, and every `AGENTS.md` (and legacy `CLAUDE.md`) that applies to the changed paths, including nested ones. Write down for yourself what the change is supposed to do. Treat the author's claims ("tests pass", "no behaviour change", "handles X") as things to verify, not facts.

## 3. Read the code, not just the diff

Read each changed file in full around the change, and find the callers and consumers of anything whose behaviour changed (`rg`, or GitNexus `context`/`impact` where the repository is indexed). Many real bugs sit just outside the diff: a caller that relies on the old behaviour, a second copy of the logic that was not updated, a config file that still names the old value.

## 4. Check

- **Approach:** step back from the lines and ask whether this is the most streamlined, clean and DRY way to reach the goal. Look for a simpler design, fewer moving parts, logic duplicated within the change or with existing code, helpers that already exist, and layers or abstractions the goal does not need. When you suggest a different approach, sketch it briefly and say what it saves.
- **Correctness:** does it do what the intent says? Edge cases, empty and error inputs, failure handling, concurrency, off-by-one, and resource cleanup.
- **Security:** injection, unvalidated external input, secrets in code or logs, permissions widened.
- **Tests:** do tests exist for the changed behaviour, and would they fail if the change were reverted? Run the project's tests and checks for the affected area. Report what you ran and the result.
- **Conventions:** follows the repository's patterns, naming and `AGENTS.md` rules.
- **Docstrings and comments:** each new or changed docstring says what the function does or returns and what each parameter is used for, in literal words. Report any that a reader would have to decode, quoting the phrase.
- **Reinvention:** hand-written code where an existing dependency or an actively maintained library already does the job.
- **Scope:** unrelated changes, speculative abstractions, or leftover debugging code.
- **Follow-through:** docs, `AGENTS.md`, architecture models and V-NOC notes updated where the change affects them; implementation-outline step comments kept in the code.

## 5. Report

Write the report in chat, in complete sentences. Lead with findings, ordered by severity:

- **Blocking:** wrong behaviour, data loss, security problems, or broken builds or tests.
- **Should fix:** real problems that are not blocking, such as missing tests or a missed caller.
- **Suggestion:** a clearly better alternative that is optional. A simpler overall approach belongs under should fix instead when the current one adds real maintenance cost.
- **Question:** something you could not decide from the evidence.

Each finding gives the location (`path:line`), what is wrong and why it matters, and a suggested fix. Do not pad the review with praise, restated diffs or style nits a formatter would catch. If you find no problems, say so plainly.

End with what you verified (tests run, behaviour traced) and what you could not verify, and why.

Post the review to GitHub only if the user asks, as a comment (`gh pr review <n> --comment --body-file <file>`, or inline comments through `gh api`), never as an approval or a change request.
