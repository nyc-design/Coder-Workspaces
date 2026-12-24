#!/usr/bin/env bash
# Apply settings from /usr/local/share/workspace-settings.d/*.json manifests.
#
# .user    -> ~/.local/share/code-server/User/settings.json
#             written ONCE on first creation; user edits preserved on subsequent boots.
# .machine -> ~/.local/share/code-server/Machine/settings.json   (code-server)
#             -> ~/.vscode-server/data/Machine/settings.json     (vscode-web)
#             overwritten every boot; this is the template-managed default surface.
#             A top-level setting whose whole value is "${env:NAME}" takes the value of that
#             environment variable, so a secret can be declared here without being in the manifest.
# .keybindings -> ~/.local/share/code-server/User/keybindings.json
#             arrays joined in manifest order and refreshed every boot. Shortcuts the user added
#             stay after ours, so theirs win. VS Code has no machine-level keybindings file, and
#             VS Code Web keeps user keybindings in the browser, so only code-server gets them.
#
# Manifests are merged in filename-sort order; later wins on key collisions (so Tier 2 / per-env
# manifests can override Tier 1 base defaults if they really want to).

set -euo pipefail

log() { printf '[settings-apply] %s\n' "$*"; }

MANIFEST_DIR="${MANIFEST_DIR:-/usr/local/share/workspace-settings.d}"
USER_FILE="${CODE_SERVER_USER_SETTINGS:-$HOME/.local/share/code-server/User/settings.json}"
MACHINE_FILE_CS="${CODE_SERVER_MACHINE_SETTINGS:-$HOME/.local/share/code-server/Machine/settings.json}"
MACHINE_FILE_WEB="${VSCODE_WEB_MACHINE_SETTINGS:-$HOME/.vscode-server/data/Machine/settings.json}"
KEYBINDINGS_FILE="${CODE_SERVER_USER_KEYBINDINGS:-$HOME/.local/share/code-server/User/keybindings.json}"
# The manifest shortcuts written on the last boot, so that ones we changed or removed can be taken out.
KEYBINDINGS_APPLIED_FILE="$KEYBINDINGS_FILE.applied-defaults"

if [ ! -d "$MANIFEST_DIR" ]; then
  log "no manifest dir at $MANIFEST_DIR; nothing to apply"
  exit 0
fi

if ! command -v jq > /dev/null 2>&1; then
  log "jq not available; cannot merge settings" >&2
  exit 0
fi

shopt -s nullglob
manifests=("$MANIFEST_DIR"/*.json)
if [ ${#manifests[@]} -eq 0 ]; then
  log "no *.json manifests in $MANIFEST_DIR"
  exit 0
fi

# Merge .user across all manifests (later wins).
USER_MERGED=$(jq -s 'reduce .[] as $m ({}; . * ($m.user // {}))' "${manifests[@]}")
# Merge .machine across all manifests (later wins).
MACHINE_MERGED=$(jq -s 'reduce .[] as $m ({}; . * ($m.machine // {}))' "${manifests[@]}")
# Replace each "${env:NAME}" value with that environment variable, or drop the setting when the
# variable is unset or empty. jq reads the variable itself, so a secret stays out of the process list.
MACHINE_MERGED=$(jq 'with_entries(
  if (.value | type == "string" and test("^\\$\\{env:\\w+\\}$"))
  then .value = env[.value[6:-1]] | select((.value // "") != "")
  else . end)' <<< "$MACHINE_MERGED")
KEYBINDINGS_MERGED=$(jq -s 'map(.keybindings // []) | add' "${manifests[@]}")

write_pretty() {
  local target="$1" payload="$2"
  mkdir -p "$(dirname "$target")"
  printf '%s\n' "$payload" | jq '.' > "$target"
}

if [ "$USER_MERGED" != "{}" ]; then
  if [ ! -f "$USER_FILE" ]; then
    log "writing initial code-server User settings -> $USER_FILE"
    write_pretty "$USER_FILE" "$USER_MERGED"
  else
    log "code-server User settings already present at $USER_FILE; leaving in place"
  fi
else
  log "no .user keys in any manifest"
fi

if [ "$MACHINE_MERGED" != "{}" ]; then
  log "writing code-server Machine settings -> $MACHINE_FILE_CS"
  write_pretty "$MACHINE_FILE_CS" "$MACHINE_MERGED"
  log "writing vscode-web   Machine settings -> $MACHINE_FILE_WEB"
  write_pretty "$MACHINE_FILE_WEB" "$MACHINE_MERGED"
  chmod 600 "$MACHINE_FILE_CS" "$MACHINE_FILE_WEB"
else
  log "no .machine keys in any manifest"
fi

# Prints the JSON array in FILE without comments and trailing commas, both of which VS Code
# allows. Prints [] for a missing or empty file, and fails when FILE is not a JSON array.
# Strings are matched first, so "//" inside one is kept.
read_keybindings() {
  local file="$1"
  [ -s "$file" ] || { echo '[]'; return; }
  jq -Rse '"(?<string>\"(?:\\\\.|[^\"\\\\])*\")" as $string
    | gsub($string + "|//[^\n]*|/\\*[\\s\\S]*?\\*/"; .string // " ")
    | gsub($string + "|,(?=\\s*[}\\]])"; .string // "")
    | if test("\\S") then fromjson else [] end
    | if type == "array" then . else error("not a JSON array") end' "$file"
}

if ! existing=$(read_keybindings "$KEYBINDINGS_FILE" 2> /dev/null); then
  log "cannot parse $KEYBINDINGS_FILE; leaving in place" >&2
else
  applied=$(read_keybindings "$KEYBINDINGS_APPLIED_FILE" 2> /dev/null) || applied='[]'
  refreshed=$(jq -n --argjson existing "$existing" --argjson applied "$applied" --argjson defaults "$KEYBINDINGS_MERGED" \
    '$defaults + ($existing - $applied - $defaults)')
  # Rewriting the file drops its comments, so it is only written when a shortcut changed.
  if ! jq -en --argjson existing "$existing" --argjson refreshed "$refreshed" '$existing == $refreshed' > /dev/null; then
    log "refreshing default code-server keybindings -> $KEYBINDINGS_FILE"
    write_pretty "$KEYBINDINGS_FILE" "$refreshed"
  fi
  write_pretty "$KEYBINDINGS_APPLIED_FILE" "$KEYBINDINGS_MERGED"
fi

log "done"
