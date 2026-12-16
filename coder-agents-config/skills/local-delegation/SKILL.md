---
name: local-delegation
description: Delegate native work to Claude Code or Codex CLI on the user's Mac (macdev) or Windows PC (windev) through Desktop Commander. Use for parallel local agents, progress checks and session follow-ups.
---

# Delegate to a local CLI

Keep coordination in Coder. For a known command such as running a test suite, use the platform MCP directly. Use a local agent for independent work that needs judgment on the machine, such as diagnosing a native test failure. This starts a CLI session, not a desktop GUI conversation.

## Prepare each assignment

1. Read `mac-development` before using `macdev` or `windows-development` before using `windev`. Follow that skill's discovery, availability and machine safety rules. Discover Desktop Commander's process launch, output and status tools through the selected proxy.
2. Confirm the user authorized local delegation and the target machine. Honor the requested CLI. If both are available and the choice of provider is unclear, ask. Count local sessions toward the `coder-subagents` two-agent limit, including finished sessions. Do not use a local CLI to bypass a limit.
3. Check the CLI version and help in Desktop Commander's shell. Use the machine's existing sign-in. If the CLI is missing, needs login or requires permission, report the blocker. Never copy credentials, install tools or disable approvals to make a run unattended.
4. Verify the remote repository, working tree status and exact commit. Workspace edits are not visible on the machine. Fetch an authorized published revision or report what is missing. Never switch the user's checkout. From the repository, create a separate worktree for each assignment. For example, run `git worktree add --detach ../gamer-mac-test VERIFIED_SHA` for testing. For authorized edits use a unique branch with `git worktree add -b feat/windows-audio ../gamer-win-audio VERIFIED_SHA`. Verify `git rev-parse HEAD` in the new directory and follow the platform skill's build preparation there.

## Start and monitor

Give each agent a bounded task, its directory and commit, allowed files and commands, relevant project rules, prohibited actions and the evidence to return. For example: “Run the native audio tests. Diagnose the first failure without editing source. Return the command, exit status and relevant log lines. Do not delegate, publish or change machine settings.”

On launch and resume, pass only user-requested or approved overrides: `--model MODEL` for either CLI, `--effort LEVEL` for Claude or `-c 'model_reasoning_effort="LEVEL"'` for Codex. Otherwise keep the CLI defaults. If a choice is unavailable, stop and ask before substituting.

Launch one noninteractive process per assignment in its worktree. Use a short initial wait so independent Mac and Windows jobs can run concurrently. Keep build outputs separate and serialize access to shared devices. Do not duplicate an active assignment in Coder.

These examples use fixed prompts in a POSIX shell or PowerShell. Use literal arguments or pass dynamic text through stdin rather than interpolating user text into shell commands. For Codex stdin, replace the prompt with `-`.

```sh
claude -p --output-format json 'Diagnose the native audio test failure without editing files. Report commands and results.'
codex exec --json 'Diagnose the native audio test failure without editing files. Report commands and results.'
```

Record the machine, CLI, worktree, commit, task and process ID in the chat context. Poll that process for new output in bounded chunks. A timeout or silent Claude process is not a failure. Check status before retrying a launch. If the proxy truncates output, retrieve the remaining pages. Keep secrets and unrelated machine data out of reports.

- Claude returns a JSON result at completion. Save `session_id` and inspect `is_error` and `result`.
- Codex emits one JSON event per line. Save `thread_id` from `thread.started`. Track completed commands and agent messages, then check for `turn.completed`, `turn.failed` or an error.

## Follow up and collect

Wait for the previous process to finish. Resume on the same machine in the same worktree with the recorded CLI session or thread ID, not the process ID. Replace the placeholders below with validated IDs. Never resume the most recent session by default.

```sh
claude -p --resume SESSION_ID --output-format json 'Which test first failed? Quote the relevant assertion.'
codex exec resume --json THREAD_ID 'Which test first failed? Quote the relevant assertion.'
```

Track the new process ID. If the session ID is missing, recover the original output before starting fresh. Stop only processes you started. Check the exit status, actual test results, `git status` and any diff before accepting the report. A successful CLI turn does not mean the tests passed. Report each platform's revision, findings, unverified work and any worktrees or processes left behind. Preserve changes for review. Never force-remove a worktree or publish changes without authorization.
