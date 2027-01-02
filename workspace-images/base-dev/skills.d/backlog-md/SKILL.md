---
name: backlog-md
description: Run a project's tasks on a shared Backlog.md board that several Coder agents use at once, in two modes. In the first mode the user leads, creating and assigning tasks and starting one agent per task. In the second mode an agent leads, splitting the work, taking tasks itself and handing others to subagents. Use when the user names a Backlog task such as TASK-7, asks you to work on a task, asks to plan or run a big project with tasks, to set up Backlog.md, to move a tracker such as docs/gaps.md into Backlog.md, or to show the task board, and when a brief gives you a BACKLOG_CWD path.
---

# Projects on a shared Backlog.md board

[Backlog.md](https://github.com/MrLesk/Backlog.md) keeps a project's tasks as Markdown files. The image installs its `backlog` command and the "Backlog.md" editor extension.

Backlog.md teaches its own task workflow through guides that `backlog instructions` prints: `overview`, `task-creation`, `task-execution` and `task-finalization`. Read the matching guide before creating, working on or closing a task, and run it with `BACKLOG_CWD` like every other command. Never edit the Markdown files under `backlog/` by hand. This skill adds only what the guides do not cover, which is how several Coder agents share one board and how the user watches it.

## The two modes

- **The user leads.** The user creates and assigns tasks on the board, and starts a separate Coder Agents chat for each task, such as "work on TASK-7". Every chat runs in the repository's shared `<Repo>-Agents` workspace, in its own worktree. Before the first task chat, the user asks one agent to set up the board, and usually to split the work into tasks; that agent follows [Find or create the board](#find-or-create-the-board) and the task-creation guide. Task chats follow [Working on one task](#working-on-one-task).
- **An agent leads.** The user asks you to run the project. You split the work, take tasks yourself and hand others to subagents. Follow [Leading as an agent](#leading-as-an-agent); your subagents follow [Working on one task](#working-on-one-task).

If you cannot tell which mode applies, ask the user.

## The board

Each repository has one board, which every agent and the user share in both modes.

- **Where it is.** The board lives on the branch `backlog`, which holds only the `backlog/` folder and no code. Its worktree is at `/workspaces/worktrees/backlog/<Repo>`, for example `/workspaces/worktrees/backlog/Gamer-Arcade`. Code branches and `main` never contain `backlog/`.
- **How to reach it.** In Backlog.md 1.57, the `backlog` command reads tasks only from the checkout it runs in. So put `BACKLOG_CWD=<board>` in front of every `backlog` command, for example `BACKLOG_CWD=/workspaces/worktrees/backlog/Gamer-Arcade backlog task view TASK-7`. Each shell command starts without the previous one's exports, so repeat the prefix every time. Without it, the command prints "No Backlog.md project found". Never run `backlog init` in a code worktree because of that message.
- **Commits.** The board has `autoCommit` turned on. Every change, whether from the command line or from the web board, becomes its own commit on `backlog`, so agents never commit there. The only git command an agent runs in the board is `git -C <board> push -q origin backlog`. Push after claiming a task, after moving it to In Review, and after closing it, because a workspace can be deleted and the board must survive on GitHub.
- **Statuses.** The statuses are To Do, In Progress, In Review and Done. In Review means the work is finished and waiting for someone to review and merge it. A task moves to Done only after its work is merged. In the first mode, that means merged into the branch its pull request targets, usually `main`; in the second mode, it means merged into the lead's integration branch. A task becomes ready only when every task it depends on is Done.
- **Labels.** Whoever creates a task labels it with each part of the repository it changes, named after that part's folder. For example, a task in `services/provisioner-api/` gets the label `provisioner-api`, and a task that also changes `services/web-app/` gets `web-app` as well. Reuse the labels that existing tasks already have, which `backlog task list --json | jq -r '[.tasks[].labels[]?] | unique[]'` prints, instead of inventing a near-duplicate such as `provisioner`. Then `backlog task list -l provisioner-api` lists one part's tasks.

### One writer for each task

Agents editing different tasks at the same moment is safe, and each edit becomes its own commit. Two edits to the same task at the same moment can lose one of them, so each task has a single writer at a time:

| Action | User leads | Agent leads |
|---|---|---|
| Create or split tasks, and set dependencies and milestones | The user, or an agent the user asks | The lead |
| Assign tasks | The user | The lead |
| While assigned: the plan, notes, modified files, comments, criteria proven on the branch, and the move to In Review | The assigned agent | The assigned agent, which can be the lead |
| Move to Done | The user after merging the pull request, or any agent that sees it is merged | The lead after merging the branch |

Do not edit a task that someone else holds. Send that agent a message, or ask the user to.

### Find or create the board

1. From the repository's main checkout, run `git fetch -q origin`. Use the main checkout only for git commands that change no files, as here.
2. If `/workspaces/worktrees/backlog/<Repo>` exists, use it. If `git ls-remote --exit-code --heads origin backlog` succeeds, run `git worktree add /workspaces/worktrees/backlog/<Repo> backlog`, which checks out the board from GitHub. Never create a second board because tasks seem to be missing.
3. Otherwise, create the board with the user's approval:
   ```bash
   board=/workspaces/worktrees/backlog/<Repo>
   git worktree add --orphan -b backlog "$board" && cd "$board"
   backlog init "<Project name>" --defaults --agent-instructions none --integration-mode cli --auto-open-browser false --check-branches false
   sed -i 's/^statuses: .*/statuses: ["To Do", "In Progress", "In Review", "Done"]/' backlog/config.yml
   backlog config set autoCommit true
   git add -A && git commit -qm "backlog: create the board" && git push -q -u origin backlog
   ```
   `--agent-instructions none` keeps Backlog.md's block out of `AGENTS.md`, because that block tells agents to run `backlog` without `BACKLOG_CWD`. Instead, add one line to the repository's `AGENTS.md` in the next pull request to `main`: "Tasks are tracked with Backlog.md on the `backlog` branch, checked out at `/workspaces/worktrees/backlog/<Repo>`; read the backlog-md skill before working on a task."
4. To move an existing tracker such as `docs/gaps.md` onto the board, create one task per item. Carry over the item's completion criteria as acceptance criteria and its evidence as notes. Close items that are already done, with their evidence as the final summary. Ask the user before deleting the old file from `main`.

### Show the user the board

Check whether the board is already being served: `curl -s http://127.0.0.1:6420/api/status` prints `"initialized":true` and the board's `projectPath` if it is. If not, start it in the background from the board: `cd <board> && backlog browser --no-open --port 6420`. The user's link is `printf '%s\n' "$VSCODE_PROXY_URI" | sed 's/{{port}}/6420/'`, and the page updates as agents change tasks. The server stops when the workspace stops, so start it again after a restart. The user can also see the board in this workspace's code-server. The Backlog.md extension finds a board only in a `backlog/` folder at the top of a folder open in the window, so the main checkout shows no tasks. Add the board folder to the window with **File > Add Folder to Workspace**, then run **Backlog: Open Kanban Board**. Edits made on either board are committed like an agent's edits.

The image's `backlog` is built by this repository with a patch, and `backlog --version` ends in `+coder.<N>`. Upstream's server answers its API only for loopback host names, so through the Coder link it refuses every API call. The patch also trusts the Coder link for the server's port, which it reads from `VSCODE_PROXY_URI`, together with that link's `https://` origin.

If the browser shows Backlog.md's project initialization wizard for a board that exists, the board's API calls were refused. The wizard does not mean the project is missing, so never run `backlog init` because of it. The usual causes are a `backlog` without the `+coder` suffix, or a server started without `VSCODE_PROXY_URI` in its environment. Stop that server and start it again from the board.

## Working on one task

This section is for an agent the user started on a task, and for a subagent the lead started.

1. Find the board, read the task with `backlog task view <TASK-ID>` and read the task-execution guide.
2. Check that the task is yours to take. In the first mode, the user named it, or gave you all tasks of a part of the repository. In the second mode, the lead's brief named it. Then claim it with `backlog task edit <TASK-ID> -s "In Progress" -a @<your name>`, and push the board. Your name is the branch you are about to create, such as `task-7-save-format`; in the second mode, the brief gives it.
3. Create your own code worktree (see the `git-worktrees` skill). In the first mode, branch from `origin/main`. In the second mode, branch from the lead's integration branch.
4. Record your plan in the task before coding. Add notes and modified files as you go. Write questions as task comments, for example `--comment "Which save format?" --comment-author @<your name>`, and ask the user or the lead directly as well.
5. If the work needs changes outside the task, stop and ask the user or the lead instead of widening the task.
6. When the work is finished, check only the acceptance criteria you proved on your branch. Then commit and push your branch.
   - **First mode:** open one pull request to `main`, and add it to the task with `--add-ref <pull request URL>`. Write the final summary, move the task to In Review, push the board and tell the user. Move the task to Done only when the pull request is merged.
   - **Second mode:** do not open a pull request. Move the task to In Review, push the board, and report your branch, commit, what you verified and how, and anything left open. The lead writes the final summary and moves the task to Done after merging.

## Leading as an agent

The lead plans the work, takes tasks itself and hands others to subagents.

### Set up

1. Find or create the board, and send the user its link.
2. Create your worktree on one integration branch for the request, such as `feat/arcade-v1`. Subagents branch from it, and the request gets one pull request from it to `main`.
3. Split the work as the task-creation guide describes, with dependencies and milestones. Put the tasks that settle shared interfaces and scaffolding first, because parallel work builds on them. Show the user the plan and wait for approval before starting.

### Hand out tasks and take your own

1. Run `backlog task list --ready --status "To Do" --plain` to list the tasks that can start. Choose tasks that do not change the same files or interfaces as work in progress.
2. Assign a task with `backlog task edit <TASK-ID> -a @<subagent branch>`, and brief a subagent with [subagent-brief.md](subagent-brief.md). The `coder-subagents` skill allows two subagents per chat, so give the next task to a finished subagent with `message_agent`, and ask the user before starting a third.
3. Take tasks yourself while subagents work, following [Working on one task](#working-on-one-task) with the integration branch as your name, and commit straight to the integration branch. Prefer the tasks that others depend on, such as shared interfaces, scaffolding and fixes found while integrating. Keep each slice small, so that a finished subagent does not wait long for you.
4. Between slices, call `wait_agent` with a short `timeout_seconds`, such as 30, for each running subagent. Integrate finished work before you start your next slice.

### Integrate a finished task

1. Read the subagent's report: its branch, commit, test evidence and open issues.
2. Commit your own work in progress on the integration branch.
3. Run `git diff --exit-code <integration branch>...<subagent branch> -- backlog/`. It must show nothing; if it does, ask the subagent to remove those changes from its branch.
4. Merge the subagent's branch into the integration branch, and run the project's checks.
5. Close the task as the task-finalization guide describes: check the remaining criteria with evidence, write the final summary, move it to Done, and push the board and the integration branch.
6. Look for newly ready tasks, and hand them out.

When every task in the request is Done, open the pull request from the integration branch and add its link to the tasks with `--add-ref`.

### Resume after a compaction or in a new chat

Find the board and your integration worktree with `git worktree list`, and your subagents with `list_agents`. Compare `backlog task list --status "In Progress" --plain` and `--status "In Review"` with the subagents' branches and reports. Start the web board again if port 6420 does not answer, as described in "Show the user the board".
