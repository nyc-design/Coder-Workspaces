#!/usr/bin/env bash
# `just -g backlog-board`: Caddy on 6420 serves a Backlog.md board from 6421 at the Coder
# host, rejects other hosts and origins, reuses healthy servers and recovers dead ones.
# Skips without caddy or backlog, and when 6420 or 6421 is busy so a live board is never replaced.
set -euo pipefail

for tool in caddy backlog jq curl ss; do
    command -v "$tool" >/dev/null || { echo "SKIP: $tool is not installed"; exit 0; }
done
if [[ -n "$(ss -Hltn 'sport = :6420 or sport = :6421')" ]]; then
    echo "SKIP: port 6420 or 6421 is in use"
    exit 0
fi

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly T="$(mktemp -d)"
readonly caddyfile="$repo_root/workspace-images/base-dev/skills.d/backlog-md/Caddyfile"
# Matches only this test's Caddy, not a system caddy.service that the apt package may start.
readonly caddy_pattern="caddy run --adapter caddyfile --config $caddyfile"
stop_servers() {
    pkill -f 'backlog browser --no-open --port 6421' || true
    pkill -f "$caddy_pattern" || true
    pkill -f 'http.server 6420' || true
    sleep 1
}
trap 'stop_servers; rm -rf "$T"' EXIT

export HOME="$T/home" XDG_STATE_HOME="$T/state" BACKLOG_BOARD_CADDYFILE="$caddyfile"
export VSCODE_PROXY_URI='https://{{port}}--main--Test--owner.apps.example.test'
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
readonly host='6420--main--Test--owner.apps.example.test'
mkdir -p "$HOME"

board_recipe() { timeout 70 just --justfile "$repo_root/workspace-images/base-dev/just.d/10-base.just" --working-directory "$T" backlog-board "$@"; }
make_board() {
    git init -q -b backlog "$1"
    (cd "$1" && backlog init "$2" --defaults --agent-instructions none --integration-mode cli \
        --auto-open-browser false --check-branches false >/dev/null && backlog config set autoCommit true >/dev/null)
}
# Prints the HTTP status of a request through Caddy; the remaining arguments are curl options.
status_of() { local path="$1"; shift; curl -s -o /dev/null -w '%{http_code}' "$@" "http://127.0.0.1:6420$path"; }
server_pids() { echo "$(pgrep -f 'backlog browser --no-open --port 6421' | sort | tr '\n' ' ')/$(pgrep -f "$caddy_pattern" | tr '\n' ' ')"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

make_board "$T/board" "Populated"
(cd "$T/board" && backlog task create "First task" >/dev/null)

[[ "$(board_recipe "$T/board")" == "https://$host/" ]] || fail "the recipe did not print the Coder link"
curl -fsS -H "Host: $host" http://127.0.0.1:6420/api/status | jq -e '.initialized' >/dev/null || fail "status is not initialized"
[[ "$(curl -fsS -H "Host: $host" http://127.0.0.1:6420/api/config | jq -r .projectName)" == Populated ]] || fail "config has the wrong project"
[[ "$(curl -fsS -H "Host: $host" http://127.0.0.1:6420/api/tasks | jq length)" == 1 ]] || fail "tasks are missing"

# A browser edit sends the HTTPS origin; autoCommit commits it on the board branch.
commits_before="$(git -C "$T/board" rev-list --count HEAD 2>/dev/null || echo 0)"
created="$(status_of /api/tasks -X POST -H "Host: $host" -H "Origin: https://$host" -H 'Content-Type: application/json' -d '{"title":"From the browser"}')"
[[ "$created" == 201 ]] || fail "creating a task through the proxy returned $created"
(( $(git -C "$T/board" rev-list --count HEAD) > commits_before )) || fail "autoCommit did not commit the browser edit"
[[ "$(status_of /api/status -H 'Host: unexpected.invalid')" == 403 ]] || fail "an unexpected host was accepted"
[[ "$(status_of /api/status -H "Host: $host" -H 'Origin: https://evil.invalid')" == 403 ]] || fail "an unexpected origin was accepted"
[[ "$(status_of /api/status -H "Host: $host" -H "Origin: http://$host")" == 403 ]] || fail "a plain HTTP origin was accepted"

websocket_status() {
    curl -s -i --max-time 2 -H "Host: $host" -H "Origin: $1" -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
        -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' http://127.0.0.1:6420/ | head -1 | cut -d' ' -f2 || true
}
[[ "$(websocket_status "https://$host")" == 101 ]] || fail "the WebSocket upgrade failed"
[[ "$(websocket_status https://evil.invalid)" == 403 ]] || fail "a WebSocket from an unexpected origin was accepted"

before="$(server_pids)"
board_recipe "$T/board" >/dev/null
[[ "$(server_pids)" == "$before" ]] || fail "a second call replaced healthy servers"

# Two agents calling at once must leave one board server and one Caddy.
stop_servers
board_recipe "$T/board" >/dev/null & board_recipe "$T/board" >/dev/null & wait
[[ "$(pgrep -fc "$caddy_pattern")" == 1 ]] || fail "parallel calls started more than one Caddy"
[[ "$(ss -Hltn 'sport = :6421' | wc -l)" == 1 ]] || fail "parallel calls started more than one board server"

pkill -f 'backlog browser --no-open --port 6421'; sleep 1
board_recipe "$T/board" >/dev/null || fail "the recipe did not restart a dead board server"

make_board "$T/new" "New"
board_recipe "$T/new" >/dev/null
[[ "$(curl -fsS -H "Host: $host" http://127.0.0.1:6420/api/config | jq -r .projectName)" == New ]] || fail "the new board was not served"
[[ "$(curl -fsS -H "Host: $host" http://127.0.0.1:6420/api/tasks | jq length)" == 0 ]] || fail "the new board is not empty"

if board_recipe "$T/missing" 2>/dev/null; then fail "a missing board was accepted"; fi
if ! compgen -G '/workspaces/worktrees/backlog/*/backlog/config.yml' >/dev/null && board_recipe 2>/dev/null; then
    fail "the default board lookup succeeded without a board"
fi

stop_servers
setsid -f python3 -m http.server 6420 --bind 127.0.0.1 >/dev/null 2>&1 </dev/null
sleep 1
if board_recipe "$T/board" 2>/dev/null; then fail "a foreign program on 6420 was accepted"; fi

echo "test-backlog-board: ok"
