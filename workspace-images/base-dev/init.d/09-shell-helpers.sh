#!/usr/bin/env bash
set -eu

log() { printf '[shell-helpers] %s\n' "$*"; }

# The git, template, LikeC4 and skill helpers moved to the global justfile
# (`just -g`, see 14-global-justfile.sh). Remove their old ~/.bashrc blocks.
for block in "GitHub Helper Function" "Git Helper Function" "Template Helper Functions" \
  "GCP Secrets Refresh Helper" "LikeC4 Dev Helper" "Skills Helper"; do
  sed -i -e "/^# --- ${block} ---\$/,/^# --- End ${block} ---\$/d" ~/.bashrc || true
done

# gcp-refresh-secrets stays a shell function: it loads the secrets into the
# calling shell, which a just recipe cannot do.
log "adding gcp-refresh-secrets helper function"
cat >> ~/.bashrc <<'EOF'

# --- GCP Secrets Refresh Helper ---
# Function shadows the script and refreshes secrets in current + future shells
gcp-refresh-secrets() {
  local script="/usr/local/bin/gcp-refresh-secrets"
  if [[ ! -x "$script" ]]; then
    echo "gcp-refresh-secrets script not found at $script"
    return 1
  fi
  # Run script with --emit: updates .bashrc (future shells) and outputs export statements
  # Stderr goes to terminal (user sees warnings), only stdout captured for eval
  local output
  output=$("$script" --emit) || {
    echo "Failed to refresh secrets."
    return 1
  }
  # Eval the export statements to load secrets into current shell
  eval "$output"
  echo "GCP secrets refreshed (current shell + future shells)."
}
# --- End GCP Secrets Refresh Helper ---
EOF
