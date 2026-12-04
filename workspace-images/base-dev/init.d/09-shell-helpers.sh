#!/usr/bin/env bash
set -eu

log() { printf '[shell-helpers] %s\n' "$*"; }

# The git, template, LikeC4, skill and GCP secrets helpers moved to the global justfile
# (`just -g`, see 14-global-justfile.sh). Remove their old ~/.bashrc blocks.
for block in "GitHub Helper Function" "Git Helper Function" "Template Helper Functions" \
  "GCP Secrets Refresh Helper" "LikeC4 Dev Helper" "Skills Helper"; do
  sed -i -e "/^# --- ${block} ---\$/,/^# --- End ${block} ---\$/d" ~/.bashrc || true
done
log "removed the old helper functions from ~/.bashrc; run 'just -g' to list their recipes"
