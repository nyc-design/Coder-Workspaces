#!/usr/bin/env bash
# Checks a built `backlog` binary the way a browser reaches `backlog browser` through a Coder link:
# the Coder host with its https:// origin works for reads, edits and the WebSocket, and other hosts
# and origins are still refused. Usage: smoke-test.sh <path to backlog>
set -euo pipefail

backlog="$(realpath "$1")"
port=46420
work="$(mktemp -d)"
trap 'pkill -f "$backlog browser --no-open --port $port" || true; rm -rf "$work"' EXIT
export VSCODE_PROXY_URI='https://{{port}}--main--Test--owner.apps.example.test'
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
coder_host="$port--main--test--owner.apps.example.test"
fail() { echo "FAIL: $*" >&2; exit 1; }

"$backlog" --version
git init -q -b backlog "$work/board"
cd "$work/board"
"$backlog" init Smoke --defaults --agent-instructions none --integration-mode cli --auto-open-browser false --check-branches false > /dev/null
"$backlog" config set autoCommit true > /dev/null
"$backlog" task create "First task" > /dev/null
setsid -f "$backlog" browser --no-open --port "$port" > "$work/server.log" 2>&1 < /dev/null
for _ in $(seq 40); do curl -s -o /dev/null "http://127.0.0.1:$port/" && break; sleep 0.25; done

# Prints the HTTP status of a request to the board; the remaining arguments are curl options.
status_of() { local path="$1"; shift; curl -s -o /dev/null -w '%{http_code}' "$@" "http://127.0.0.1:$port$path"; }
# Prints the HTTP status of a WebSocket upgrade with the given Host and Origin.
websocket_status() {
  curl -s -i --max-time 2 -H "Host: $1" -H "Origin: $2" -H 'Connection: Upgrade' -H 'Upgrade: websocket' \
    -H 'Sec-WebSocket-Version: 13' -H 'Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==' "http://127.0.0.1:$port/" \
    | head -1 | cut -d' ' -f2 | tr -d '\r' || true
}
coder=(-H "Host: $coder_host" -H "Origin: https://$coder_host")
json=(-H 'Content-Type: application/json')

curl -fsS "${coder[@]}" "http://127.0.0.1:$port/api/status" | jq -e '.initialized' > /dev/null || fail "status through the Coder host"
[[ "$(curl -fsS "${coder[@]}" "http://127.0.0.1:$port/api/config" | jq -r .projectName)" == Smoke ]] || fail "config through the Coder host"
[[ "$(curl -fsS "${coder[@]}" "http://127.0.0.1:$port/api/tasks" | jq length)" == 1 ]] || fail "tasks through the Coder host"
commits_before="$(git rev-list --count HEAD)"
[[ "$(status_of /api/tasks -X POST "${coder[@]}" "${json[@]}" -d '{"title":"From the browser"}')" == 201 ]] || fail "creating a task"
task_id="$(curl -fsS "${coder[@]}" "http://127.0.0.1:$port/api/tasks" | jq -r '.[] | select(.title == "From the browser") | .id')"
[[ "$(status_of "/api/tasks/$task_id" -X PUT "${coder[@]}" "${json[@]}" -d '{"status":"In Progress"}')" == 200 ]] || fail "moving a task"
sleep 1
(( $(git rev-list --count HEAD) > commits_before )) || fail "autoCommit did not commit the browser edits"
[[ "$(websocket_status "$coder_host" "https://$coder_host")" == 101 ]] || fail "WebSocket through the Coder host"

[[ "$(status_of /api/status)" == 200 ]] || fail "loopback without an origin"
[[ "$(status_of /api/status -H "Origin: http://127.0.0.1:$port")" == 200 ]] || fail "loopback with its own origin"
[[ "$(status_of /api/status -H 'Host: unexpected.invalid')" == 403 ]] || fail "an unexpected host was accepted"
[[ "$(status_of /api/status -H "Host: $coder_host" -H 'Origin: https://evil.invalid')" == 403 ]] || fail "an unexpected origin was accepted"
[[ "$(status_of /api/status -H "Host: $coder_host" -H "Origin: http://$coder_host")" == 403 ]] || fail "an http:// origin was accepted"
[[ "$(status_of /api/status -H "Host: 1$coder_host")" == 403 ]] || fail "another port's Coder host was accepted"
[[ "$(websocket_status "$coder_host" https://evil.invalid)" == 403 ]] || fail "a WebSocket from an unexpected origin was accepted"
echo "backlog.md smoke test: ok"
