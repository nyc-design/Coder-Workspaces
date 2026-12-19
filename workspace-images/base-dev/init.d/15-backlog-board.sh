#!/usr/bin/env bash
# Serve this workspace's Backlog.md board again after a restart, so its Coder link works before
# any agent runs. Does nothing without exactly one board under /workspaces/worktrees/backlog.
set -uo pipefail
shopt -s nullglob

configs=(/workspaces/worktrees/backlog/*/backlog/config.yml)
(( ${#configs[@]} == 1 )) || exit 0

if url="$(just -g backlog-board "${configs[0]%/backlog/config.yml}" 2>&1)"; then
  printf '[backlog-board] serving the board at %s\n' "$url"
else
  printf '[backlog-board] could not start the board:\n%s\n' "$url"
fi
exit 0
