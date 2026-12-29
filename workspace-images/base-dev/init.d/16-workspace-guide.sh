#!/usr/bin/env bash
# Write the user's guide, ~/WORKSPACE-GUIDE.md, from the guide.md of every image folder in this image.
# install-workspace-layer names each part after its layer, such as 00-base.md, so sorted order puts base-dev first.
set -euo pipefail

parts_dir="${WORKSPACE_GUIDE_PARTS_DIR:-/usr/local/share/workspace-guide.d}"
guide="$HOME/WORKSPACE-GUIDE.md"

if ! compgen -G "$parts_dir/*.md" > /dev/null; then
  echo "[workspace-guide] no guide parts in $parts_dir; skipping"
  exit 0
fi

{
  echo "<!-- Rewritten on every workspace start. Edit workspace-images/<image>/guide.md in Coder-Workspaces instead. -->"
  for part in "$parts_dir"/*.md; do
    echo
    cat "$part"
  done
} > "$guide"
echo "[workspace-guide] wrote $guide"
