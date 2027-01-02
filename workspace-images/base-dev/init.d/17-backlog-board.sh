#!/usr/bin/env bash
# Serve the repository's Backlog.md board on port 6420 when this workspace already has the board checked out.
# A missing board is not checked out here, because every workspace would then serve and change its own copy.
set -euo pipefail

log() { printf '[backlog-board] %s\n' "$*"; }

boards_dir="${BACKLOG_BOARDS_DIR:-/workspaces/worktrees/backlog}"
port="${BACKLOG_BOARD_PORT:-6420}"
server_log="${BACKLOG_BOARD_LOG:-/tmp/backlog-board.log}"

shopt -s nullglob
boards=("$boards_dir"/*/backlog)
if [[ ${#boards[@]} -eq 0 ]] || ! command -v backlog > /dev/null; then
  log "no board checked out in $boards_dir; skipping"
  exit 0
fi
board="$(dirname "${boards[0]}")"

# `backlog browser` would pick another port, and the user's link names this one.
if (: < "/dev/tcp/127.0.0.1/$port") 2> /dev/null; then
  log "port $port is already in use; not starting the board"
  exit 0
fi

# Fast-forward only, so tasks changed here and not yet pushed are never overwritten.
if ! GIT_TERMINAL_PROMPT=0 timeout 30 git -C "$board" fetch -q origin backlog \
  || ! git -C "$board" merge -q --ff-only origin/backlog; then
  log "could not update $board from GitHub; serving it as it is"
fi

cd "$board"
nohup setsid backlog browser --no-open --port "$port" > "$server_log" 2>&1 < /dev/null &
log "serving $board on port $port; output in $server_log"
