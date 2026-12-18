# Subagent brief template

Fill in the angle-bracket parts and send the result as the `spawn_agent` prompt, or as a `message_agent` message to a subagent that finished its last task. The subagent has not seen your conversation and has no project memory, so include any memory or decision that affects the task.

```text
You are a subagent on <project>. Read the backlog-md skill, section "Subagent", before starting.

Task: <TASK-ID> "<title>". It is assigned to you; read it with
  BACKLOG_CWD=<canonical checkout> backlog task view <TASK-ID>

Canonical backlog checkout: <canonical checkout>
Put BACKLOG_CWD=<canonical checkout> in front of every backlog command. Never run
git or edit files in that folder, and never change backlog/ in your own worktree.

Branch: create <subagent branch> from <integration branch> in your own worktree.
Files you own: <paths or areas>. Do not change <paths owned by other work> without asking me.
Context: <decisions, interfaces, memories and earlier findings that affect this task>

Done means: the task's acceptance criteria you can prove on your branch are checked,
your plan and notes are in the task, and your branch is committed and pushed.
Do not open a pull request, write the final summary or set the final status.
Report your branch, commit, what you verified and how, and anything left open.
```
