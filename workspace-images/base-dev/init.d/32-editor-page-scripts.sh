#!/usr/bin/env bash
# Runs each code-server extension's page-script installer before code-server starts, so the editor's
# first page load already has the extension's script and no extension asks for a reload.
#
# Some extensions (Background Video, Background Images) run a script in the editor page itself. The
# page only loads scripts listed in code-server's workbench.html, and a new container's code-server
# install is pristine, so an extension that adds its script at activation is always too late for the
# page that activated it. Such an extension declares an installer in its package.json:
#   "codeServer": { "installPage": "./dist/install-page.js" }
# which is run with code-server's own Node as
#   install-page.js --app-root <code-server>/lib/vscode --user-data-dir ~/.local/share/code-server
# It is the same code the extension runs at activation, which then finds nothing to change.
#
# Runs after 30-extensions-activate.sh has linked this workspace's extensions. An installer that fails
# or takes longer than EDITOR_PAGE_SCRIPT_TIMEOUT seconds is logged and skipped; the extension then
# falls back to installing at activation and offering a reload.

set -uo pipefail

CODE_SERVER_EXTENSIONS_DIR="${CODE_SERVER_EXTENSIONS_DIR:-/home/coder/.vscode-extensions/code-server}"
CODE_SERVER_USER_DATA_DIR="${CODE_SERVER_USER_DATA_DIR:-/home/coder/.local/share/code-server}"
CODE_SERVER_BIN="${CODE_SERVER_BIN:-$(command -v code-server || true)}"
TIMEOUT_SECONDS="${EDITOR_PAGE_SCRIPT_TIMEOUT:-60}"

log() { printf '[editor-page-scripts] %s\n' "$*"; }

if [ -z "$CODE_SERVER_BIN" ] || [ ! -d "$CODE_SERVER_EXTENSIONS_DIR" ]; then
  log "no code-server or no $CODE_SERVER_EXTENSIONS_DIR; nothing to do"
  exit 0
fi

# The install that will serve the page: <root>/bin/code-server, with <root>/lib/node and <root>/lib/vscode.
code_server_root="$(cd "$(dirname "$(readlink -f "$CODE_SERVER_BIN")")/.." && pwd -P)"
node="$code_server_root/lib/node"
app_root="$code_server_root/lib/vscode"
if [ ! -x "$node" ] || [ ! -f "$app_root/out/vs/code/browser/workbench/workbench.html" ]; then
  log "unexpected code-server layout at $code_server_root; skipping"
  exit 0
fi

for extension in "$CODE_SERVER_EXTENSIONS_DIR"/*/; do
  installer="$(jq -r '.codeServer.installPage // empty' "$extension/package.json" 2>/dev/null || true)"
  [ -n "$installer" ] || continue
  name="$(basename "$extension")"
  # The installer must stay inside the extension's folder.
  script="$(readlink -f "$extension/$installer" 2>/dev/null || true)"
  case "$script" in
    "$(readlink -f "$extension")"/*) ;;
    *) log "WARN $name: installPage $installer is outside the extension; skipped"; continue ;;
  esac
  if timeout "$TIMEOUT_SECONDS" "$node" "$script" --app-root "$app_root" --user-data-dir "$CODE_SERVER_USER_DATA_DIR" 2>&1 | sed 's/^/[editor-page-scripts] /'; then
    :
  else
    log "WARN $name: installer failed or timed out; the extension will install at activation instead"
  fi
done
exit 0
