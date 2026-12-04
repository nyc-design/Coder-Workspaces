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
