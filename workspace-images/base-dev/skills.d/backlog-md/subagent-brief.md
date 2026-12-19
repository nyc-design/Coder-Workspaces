# Subagent brief template

Fill in the angle-bracket parts and send the result as the `spawn_agent` prompt, or as a `message_agent` message to a subagent that finished its last task. The subagent has not seen your conversation and has no project memory, so include any memory or decision that affects the task.

```text
You are a subagent on <project>, and I am the lead agent. Read the backlog-md skill,
section "Working on one task", before starting. You are in the second mode: an agent leads.

Task: <TASK-ID> "<title>". It is assigned to @<subagent branch>, so that is your name.
Board: <board path>. Put BACKLOG_CWD=<board path> in front of every backlog command.

Branch: create <subagent branch> from <integration branch> in your own worktree.
Files you own: <paths or areas>. Do not change <paths owned by other work> without asking me.
Context: <decisions, interfaces, memories and earlier findings that affect this task>

Done means: the acceptance criteria you proved on your branch are checked, your plan and
notes are in the task, your branch is committed and pushed, and the task is In Review.
Do not open a pull request, write the final summary or move the task to Done.
Report your branch, commit, what you verified and how, and anything left open.
```
