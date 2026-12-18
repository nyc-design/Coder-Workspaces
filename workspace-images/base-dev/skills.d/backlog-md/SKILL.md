---
name: backlog-md
description: Run a large or from-scratch project from a Backlog.md board, either as the lead agent that splits the work into tasks and hands ready tasks to subagents, or as a subagent working on one assigned task. Use when the user asks to plan or run a big project with tasks, to set up Backlog.md, to move a tracker such as docs/gaps.md into Backlog.md, or to show the task board; when a repository with a backlog/ folder needs work spread over several agents; and when a lead agent's brief gives you a BACKLOG_CWD path.
---

# Large projects with Backlog.md

[Backlog.md](https://github.com/MrLesk/Backlog.md) keeps a project's tasks as Markdown files in the repository's `backlog/` folder. The image installs its `backlog` command and the "Backlog.md" editor extension.

Backlog.md teaches agents its own workflow. `backlog init` writes a block into `AGENTS.md` that names the guide commands for the installed version; in 1.57 they are `backlog instructions overview`, `task-creation`, `task-execution` and `task-finalization`. Read the matching guide before creating, working on or closing a task, because the guides cover task writing, acceptance criteria, plans, notes and closing. Never edit the Markdown files under `backlog/` by hand. This skill adds only what the guides do not cover: how a lead agent and its subagents share one board in a Coder workspace, and how the user watches it.

## One backlog checkout for the whole project

Every agent works in its own git worktree (see the `git-worktrees` skill). In Backlog.md 1.57, the `backlog` command reads tasks only from the checkout it runs in. A task changed in another worktree stays invisible to it, even after the change is committed on that worktree's branch; only the web board shows committed changes from other branches. So a project has one **canonical backlog checkout**, which is the lead agent's worktree. Every agent runs `backlog` against it by putting `BACKLOG_CWD` in front of each command, for example `BACKLOG_CWD=/workspaces/worktrees/feat-arcade-v1/Gamer-Arcade backlog task view TASK-12`. Repeat the prefix on every command, because each shell command starts without the previous one's exports.

This is the one exception to "never touch another agent's worktree". A subagent runs `backlog` commands in the canonical checkout, but never runs `git` there and never edits its files.

Two edits to the same task at the same moment can lose one of them; in a test, six parallel notes on one task kept five. So each task has a single writer at a time:

| Action | Who does it |
|---|---|
| Create or split tasks, and set dependencies and milestones | Lead |
| Choose ready tasks and assign them | Lead |
| While assigned: the plan, notes, modified files, questions, and checking criteria proven on the branch | The assigned subagent |
| Verify after merging, write the final summary, and set the final status | Lead |

The lead does not edit a task while a subagent owns it, and sends that subagent a message instead. Upstream's unreleased main branch shows tasks across worktrees; when a release has that, retest cross-worktree edits before relaxing this rule.

## Lead agent

### Set up the project

1. Create your worktree on one integration branch for the request, such as `feat/arcade-v1`. That worktree is the canonical backlog checkout.
2. If the repository has no `backlog/` folder, run `backlog init "<Project name>" --defaults --agent-instructions agents --integration-mode cli --auto-open-browser false`. It creates `backlog/` and adds its block to `AGENTS.md`, and it leaves a `CLAUDE.md` symlink in place. Commit both. Leave `auto_commit` off, because the lead decides when backlog changes are committed.
3. To move an existing tracker such as `docs/gaps.md` into Backlog.md, create one task per item. Carry the item's completion criteria over as acceptance criteria and its evidence as notes. Finish items that are already done with their evidence as the final summary. Ask the user before deleting the old file.
4. Split the remaining work as the task-creation guide describes, with dependencies and milestones. Put the tasks that settle shared interfaces and scaffolding first, because parallel work builds on them. Show the user the task list and wait for approval before handing out work.
5. Start the board and send the user its link, as described below.

### Hand out work

1. Run `backlog task list --ready --unassigned --plain` to list tasks whose dependencies are done and that nobody holds. Pick tasks that do not change the same files or interfaces as work already in progress.
2. Assign the task: `backlog task edit TASK-7 -s "In Progress" -a @<subagent title>`. Use the project's configured active status if it differs.
3. Brief a subagent with [subagent-brief.md](subagent-brief.md). The `coder-subagents` skill allows two subagents per chat, so give the next task to a finished subagent with `message_agent`, and ask the user before starting a third.
4. Work on something independent, or wait with `wait_agent`.

### Integrate a finished task

1. Read the subagent's report: its branch, commit, test evidence and open issues.
2. Run `git diff --exit-code <integration branch>...<subagent branch> -- backlog/`. It must show nothing. If it shows changes, ask the subagent to remove them from its branch instead of merging them.
3. Commit the pending backlog changes in the canonical checkout, for example as "backlog: checkpoint".
4. Merge the subagent's branch into the integration branch and run the project's checks.
5. Close the task as the task-finalization guide describes: check the remaining criteria with evidence, write the final summary and set the final status.
6. Commit and push, then look for newly ready tasks.

Push after each integrated task, so that losing the workspace does not lose the board. The request gets one pull request from the integration branch; milestones are checkpoints inside it unless the user asks for separate pull requests.

### Show the user the board

Start the web board once, in the background, from the canonical checkout: `backlog browser --no-open --port 6420`. Check that `curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:6420/` prints `200`. The user's link is `printf '%s\n' "$VSCODE_PROXY_URI" | sed 's/{{port}}/6420/'`, and the page updates as agents change tasks. The user can also open the canonical worktree folder in this workspace's code-server and run **Backlog: Open Kanban Board**. Ask the user not to edit a task in either board while a subagent owns it.

### Resume after a compaction or in a new chat

Find the canonical checkout with `git worktree list`, and the subagents with `list_agents`. Compare `backlog task list --status "In Progress"` with the subagents' branches and reports, and restart the board if port 6420 does not answer. Never run `backlog init` again because tasks seem to be missing; you are most likely in the wrong checkout.

## Subagent

Your brief names the canonical backlog checkout, your task and your branch.

1. Create your own worktree, branching from the integration branch (see the `git-worktrees` skill).
2. Put `BACKLOG_CWD=<canonical checkout>` in front of every `backlog` command. Never run `backlog` without it, and never change `backlog/` in your own worktree.
3. Read your task and the task-execution guide. Record your plan before coding, then add notes and modified files as you go. Write questions as task comments, for example `--comment "Which save format?" --comment-author @<your title>`, and tell the lead about them in your report.
4. Check only the acceptance criteria you have proven on your branch. Do not write the final summary or set the final status, because the lead does that after merging.
5. Commit and push your branch, but do not open a pull request. Report the branch, the commit, what you verified and how, and anything left open.
