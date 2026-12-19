# Base recipes for every workspace image. Run them with `just -g <recipe>`.
# Recipe names must be unique across all just.d fragments, because just
# rejects duplicates. Every public recipe runs in the caller's directory.

# Stage everything, commit with the message and push
[group('git'), no-cd, positional-arguments]
push +message:
    git add -A
    git commit -m "$*"
    git push

# Fetch origin and merge origin/main into the current branch
[group('git'), no-cd]
update-from-main:
    git fetch origin
    git pull --no-rebase origin main

# Fetch origin and rebase the current branch onto origin/main
[group('git'), no-cd]
rebase-onto-main:
    git fetch origin
    git pull --rebase origin main

# Download a shared justfile template into the current directory (no name lists them)
[group('templates'), no-cd]
justfile-template name="": (_shared-asset "justfile-templates" name "./" + name)

# Install a shared Excalidraw library as ~/.excalidraw/library.excalidrawlib (no name lists them)
[group('templates'), no-cd]
excalidraw-template name="": (_shared-asset "excalidraw" name home_directory() / ".excalidraw/library.excalidrawlib")

# Start the LikeC4 dev server on all interfaces
[group('tools'), no-cd]
likec4-dev port="4010":
    likec4 dev --listen 0.0.0.0 --port {{ port }}

# Install a skill globally for every agent, e.g. `skill-add vercel-labs/agent-skills --skill frontend-design`
[group('tools'), no-cd, positional-arguments]
skill-add +args:
    skills add -g "$@"

# Serve a Backlog.md board at the workspace's Coder URL and print the link; reuses a healthy board
# The board defaults to the only /workspaces/worktrees/backlog/<Repo>. `backlog browser` listens on
# 127.0.0.1:6421 and Caddy on 127.0.0.1:6420 rewrites the Coder Host and Origin it would reject.
[group('tools'), no-cd, positional-arguments]
backlog-board board="":
    #!/usr/bin/env bash
    set -euo pipefail
    board="${1:-}"
    if [[ -z "$board" ]]; then
        shopt -s nullglob
        configs=(/workspaces/worktrees/backlog/*/backlog/config.yml)
        (( ${#configs[@]} == 1 )) || { echo "Pass the board folder; found ${#configs[@]} under /workspaces/worktrees/backlog." >&2; exit 1; }
        board="${configs[0]%/backlog/config.yml}"
    fi
    board="$(realpath "$board")"
    [[ -f "$board/backlog/config.yml" ]] || { echo "$board has no backlog/config.yml. Do not run backlog init because of this; find the board first." >&2; exit 1; }
    url="$(printf '%s' "${VSCODE_PROXY_URI:?VSCODE_PROXY_URI is not set}" | sed 's/{{{{port}}/6420/; s#/*$#/#')"
    host="$(printf '%s' "$url" | sed 's#^https://##; s#/.*##')"
    caddyfile="${BACKLOG_BOARD_CADDYFILE:-/usr/local/share/workspace-skills.d/backlog-md/Caddyfile}"
    logs="${XDG_STATE_HOME:-$HOME/.local/state}/backlog-board" && mkdir -p "$logs"
    # Agents in the same workspace may call this at once; the lock keeps them from starting two servers.
    exec 9>"$logs/lock" && flock -w 60 9
    # Succeeds when the port serves this board; the Host header picks the name the request uses.
    serves_board() { curl -fsS --max-time 3 -H "Host: $2" "http://127.0.0.1:$1/api/status" 2>/dev/null | jq -e --arg path "$board" '.initialized and .projectPath == $path' >/dev/null; }
    listening() { [[ -n "$(ss -Hltn "sport = :$1")" ]]; }
    if ! serves_board 6421 127.0.0.1; then
        if listening 6421; then
            pkill -f 'backlog browser --no-open --port 6421' || { echo "Port 6421 is used by another program:" >&2; ss -Hltnp 'sport = :6421' >&2; exit 1; }
            echo "Replacing the board server that served another folder."
            sleep 1
        fi
        (cd "$board" && setsid -f backlog browser --no-open --port 6421 >"$logs/backlog.log" 2>&1 </dev/null 9>&-)
    fi
    if ! pgrep -f "caddy run --adapter caddyfile --config $caddyfile" >/dev/null; then
        if listening 6420; then echo "Port 6420 is used by another program:" >&2; ss -Hltnp 'sport = :6420' >&2; exit 1; fi
        BACKLOG_BOARD_HOST="$host" setsid -f caddy run --adapter caddyfile --config "$caddyfile" >"$logs/caddy.log" 2>&1 </dev/null 9>&-
    fi
    for _ in $(seq 30); do serves_board 6420 "$host" && break; sleep 0.5; done
    serves_board 6420 "$host" || { echo "The board did not answer through the proxy; see $logs/backlog.log and $logs/caddy.log." >&2; exit 1; }
    curl -fsS -H "Host: $host" http://127.0.0.1:6420/api/tasks | jq -e 'type == "array"' >/dev/null
    [[ "$(curl -s -o /dev/null -w '%{http_code}' -H 'Host: unexpected.invalid' http://127.0.0.1:6420/api/status)" == 403 ]] || { echo "The proxy accepted an unexpected host." >&2; exit 1; }
    echo "$url"

# Fetch project secrets into ~/.secrets (defaults to $GOOGLE_CLOUD_PROJECT)
[group('gcp'), positional-arguments]
refresh-secrets project="":
    #!/usr/bin/env bash
    set -euo pipefail
    GOOGLE_CLOUD_PROJECT="${1:-${GOOGLE_CLOUD_PROJECT:?Pass a project ID or set GOOGLE_CLOUD_PROJECT}}"
    secrets_dir="$HOME/.secrets" bashrc="$HOME/.bashrc"
    start_marker="# --- GCP Secrets Auto-Generated ---" end_marker="# --- End GCP Secrets ---"
    secret_names="$(gcloud secrets list --project "$GOOGLE_CLOUD_PROJECT" --format='value(name)' --quiet)"
    if [[ -z "$secret_names" ]]; then
        echo "No secrets found in $GOOGLE_CLOUD_PROJECT."
        exit 0
    fi
    mkdir -p "$secrets_dir" && chmod 700 "$secrets_dir"
    # Each ~/.bashrc line reads its secret file, so a new shell always sees the latest value.
    exports=""
    while IFS= read -r secret_name; do
        secret_value="$(gcloud secrets versions access latest --secret "$secret_name" --project "$GOOGLE_CLOUD_PROJECT" --quiet 2>/dev/null)" || continue
        variable_name="$(tr '[:lower:]-' '[:upper:]_' <<< "$secret_name")"
        printf '%s' "$secret_value" > "$secrets_dir/$secret_name"
        chmod 600 "$secrets_dir/$secret_name"
        exports+="export $variable_name=\"\$(cat '$secrets_dir/$secret_name' 2>/dev/null)\""$'\n'
    done <<< "$secret_names"
    touch "$bashrc"
    awk -v start="$start_marker" -v end="$end_marker" '$0 == start { skip = 1; next } $0 == end { skip = 0; next } !skip' "$bashrc" > "$bashrc.tmp"
    printf '%s\n%s%s\n' "$start_marker" "$exports" "$end_marker" >> "$bashrc.tmp"
    mv "$bashrc.tmp" "$bashrc"
    echo "Refreshed GCP secrets for $GOOGLE_CLOUD_PROJECT. Open a new terminal (or run 'source ~/.bashrc') to load them."

# Download shared-assets/<folder>/<name> to <target>, or list the folder when name is empty.
[no-cd, positional-arguments]
_shared-asset folder name target:
    #!/usr/bin/env bash
    set -euo pipefail
    folder="$1" name="$2" target="$3"
    if [[ -z "$name" ]]; then
        gh api "repos/nyc-design/Coder-Workspaces/contents/shared-assets/$folder" --jq '.[].name | select(. != ".gitkeep")'
        exit 0
    fi
    mkdir -p "$(dirname "$target")"
    curl -fsSL "https://raw.githubusercontent.com/nyc-design/Coder-Workspaces/main/shared-assets/$folder/$name" -o "$target"
    echo "Saved $name to $target"
