# Base recipes for every workspace image. Run them with `just -g <recipe>`.
# Recipe names must be unique across all just.d fragments, because just
# rejects duplicates. Every public recipe runs in the caller's directory.

# Open the workspace guide in the editor, or print it outside an editor terminal
[group('help')]
guide:
    #!/usr/bin/env bash
    set -euo pipefail
    guide="$HOME/WORKSPACE-GUIDE.md"
    # Editor terminals set VSCODE_IPC_HOOK_CLI. Without it, code-server would start a second server.
    if [[ -z "${VSCODE_IPC_HOOK_CLI:-}" ]]; then
        cat "$guide"
    elif command -v code > /dev/null; then
        code "$guide"
    else
        code-server "$guide"
    fi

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

# Start the LikeC4 dev server on all interfaces
[group('tools'), no-cd]
likec4-dev port="4010":
    likec4 dev --listen 0.0.0.0 --port {{ port }}

# Install a skill globally for every agent, e.g. `skill-add vercel-labs/agent-skills --skill frontend-design`
[group('tools'), no-cd, positional-arguments]
skill-add +args:
    skills add -g "$@"

# Update the skills our images ship to the latest version on main, without a restart
[group('tools')]
update-skills:
    #!/usr/bin/env bash
    set -euo pipefail
    share_dir="${WORKSPACE_SHARE_DIR:-/usr/local/share}"
    download="$(mktemp -d)"
    trap 'rm -rf "$download"' EXIT
    curl -fsSL https://codeload.github.com/nyc-design/Coder-Workspaces/tar.gz/refs/heads/main \
        | tar -xz -C "$download" --strip-components=1 --wildcards '*/workspace-images/*/skills.d' '*/workspace-images/*/skills-install.d'
    mkdir "$download/skills" "$download/skills-install"
    while IFS= read -r folder; do
        cp -R "$download/workspace-images/$folder/skills.d/." "$download/skills/"
        cp -R "$download/workspace-images/$folder/skills-install.d/." "$download/skills-install/"
    done < "$share_dir/workspace-image-folders"
    WORKSPACE_SKILLS_DIR="$download/skills" WORKSPACE_SKILLS_INSTALL_DIR="$download/skills-install" \
        bash "$share_dir/workspace-init.d/13-agent-skills.sh"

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
