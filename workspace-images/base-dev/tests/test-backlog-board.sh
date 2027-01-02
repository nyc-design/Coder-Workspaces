#!/usr/bin/env bash
# 17-backlog-board.sh: serves a checked-out board after updating it, keeps unpushed tasks,
# and starts nothing without a board or when the port is taken.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly INIT="$repo_root/workspace-images/base-dev/init.d/17-backlog-board.sh"
readonly T="$(mktemp -d)"
listener=""
trap '[ -z "$listener" ] || kill "$listener"; rm -rf "$T"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

export HOME="$T" GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export BACKLOG_BOARDS_DIR="$T/boards" BACKLOG_BOARD_LOG="$T/server.log"
BACKLOG_BOARD_PORT="$(node -e 'const s = require("net").createServer().listen(0, "127.0.0.1", () => { console.log(s.address().port); s.close(); })')"
export BACKLOG_BOARD_PORT
mkdir "$T/bin"
printf '#!/bin/sh\necho "$PWD $*" > "%s"\n' "$T/started" > "$T/bin/backlog"
chmod +x "$T/bin/backlog"
export PATH="$T/bin:$PATH"

started() {
  for _ in $(seq 50); do [ -s "$T/started" ] && break; sleep 0.1; done
  [ "$(cat "$T/started" 2> /dev/null)" = "$T/boards/Repo browser --no-open --port $BACKLOG_BOARD_PORT" ] \
    || fail "$1: the board was not served: $(cat "$T/started" 2> /dev/null)"
  rm "$T/started"
}
not_started() { sleep 0.5; [ ! -e "$T/started" ] || fail "$1: a server was started"; }
add_task() { echo "$2" > "$1/backlog/$2.md"; git -C "$1" add -A; git -C "$1" commit -qm "$2"; }

bash "$INIT" > /dev/null
not_started "no board"

git init -q --bare "$T/remote.git"
git init -q -b backlog "$T/other"
mkdir "$T/other/backlog"
add_task "$T/other" task-1
git -C "$T/other" remote add origin "$T/remote.git"
git -C "$T/other" push -q origin backlog
git clone -q -b backlog "$T/remote.git" "$T/boards/Repo"
add_task "$T/other" task-2
git -C "$T/other" push -q origin backlog

bash "$INIT" > /dev/null
started "board behind GitHub"
[ -f "$T/boards/Repo/backlog/task-2.md" ] || fail "the board was not updated from GitHub"

add_task "$T/boards/Repo" task-unpushed
add_task "$T/other" task-3
git -C "$T/other" push -q origin backlog
bash "$INIT" > "$T/out" 2>&1
started "board with unpushed tasks"
grep -q 'serving it as it is' "$T/out" || fail "no message about the failed update"
[ -f "$T/boards/Repo/backlog/task-unpushed.md" ] || fail "an unpushed task was lost"

node -e "require('net').createServer().listen($BACKLOG_BOARD_PORT, '127.0.0.1', () => console.log('up'))" > "$T/listening" &
listener=$!
for _ in $(seq 50); do [ -s "$T/listening" ] && break; sleep 0.1; done
bash "$INIT" > /dev/null
not_started "port in use"

echo "PASS: the board is served at start, updated safely, and skipped when it is missing or the port is in use"
