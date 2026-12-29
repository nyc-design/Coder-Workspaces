#!/usr/bin/env bash
# Add the image's shipped Excalidraw libraries to the shared library, ~/.excalidraw/library.excalidrawlib.
# The Excalidraw editor loads that file through the machine setting excalidraw.workspaceLibraryPath, and
# agents read it with excalidraw-lib. An item is added once, so an item the user deleted stays deleted.
set -euo pipefail

log() { printf '[excalidraw-library] %s\n' "$*"; }

if ! command -v excalidraw-lib > /dev/null 2>&1; then
  log "excalidraw-lib is not installed; skipping"
  exit 0
fi
excalidraw-lib seed || log "could not add the shipped libraries"
