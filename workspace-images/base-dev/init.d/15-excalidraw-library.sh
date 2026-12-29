#!/usr/bin/env bash
# Add the image's shipped Excalidraw libraries to the shared library, ~/.excalidraw/library.excalidrawlib.
# The Excalidraw editor loads that file through the machine setting excalidraw.workspaceLibraryPath, and
# agents read it with jq (excalidraw-library skill). Each shipped item is added once: its id is recorded
# in seeded-item-ids.json, so an item the user deleted in the editor is not added again.
set -euo pipefail

library="${EXCALIDRAW_LIBRARY:-$HOME/.excalidraw/library.excalidrawlib}"
shipped_dir="${EXCALIDRAW_SHIPPED_DIR:-/usr/local/share/workspace-excalidraw-libraries}"
seeded_ids="$(dirname "$library")/seeded-item-ids.json"
# The single library this repository shipped before; half of its items had no name, so it is replaced.
replaced_sha256=5459d3bfd56c408dcb16586dbc45ff3a5747480b3a4b77fa59397d996bb13cc7

log() { printf '[excalidraw-library] %s\n' "$*"; }

if ! compgen -G "$shipped_dir/*.excalidrawlib" > /dev/null; then
  log "no shipped libraries in $shipped_dir; skipping"
  exit 0
fi
mkdir -p "$(dirname "$library")"
if [[ -f "$library" && "$(sha256sum "$library" | cut -d' ' -f1)" == "$replaced_sha256" ]]; then
  rm "$library"
fi
[[ -f "$library" ]] || echo '{"libraryItems": []}' > "$library"
[[ -f "$seeded_ids" ]] || echo '[]' > "$seeded_ids"

jq -s '[.[].libraryItems[]]' "$shipped_dir"/*.excalidrawlib > "$library.shipped"
jq --slurpfile shipped "$library.shipped" --slurpfile seeded "$seeded_ids" '
  (.libraryItems // []) as $present
  | ($seeded[0] + ($present | map(.id))) as $known
  | {type: "excalidrawlib", version: 2, source: "https://github.com/nyc-design/Coder-Workspaces",
     libraryItems: ($present + ($shipped[0] | map(select(.id as $id | $known | index($id) | not))))}
' "$library" > "$library.new"
jq --slurpfile seeded "$seeded_ids" '$seeded[0] + map(.id) | unique' "$library.shipped" > "$seeded_ids.new"
mv "$library.new" "$library"
mv "$seeded_ids.new" "$seeded_ids"
rm "$library.shipped"
log "shared library has $(jq '.libraryItems | length' "$library") items"
