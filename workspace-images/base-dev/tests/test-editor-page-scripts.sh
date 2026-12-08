#!/usr/bin/env bash
# Tests 32-editor-page-scripts.sh against a fake code-server install and extensions dir.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly script="$repo_root/workspace-images/base-dev/init.d/32-editor-page-scripts.sh"
readonly fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

failures=0
chk() {
  if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; failures=$((failures + 1)); fi
}

# code-server as installed: bin/code-server (reached through a symlink, like /usr/bin/code-server), lib/node, lib/vscode.
root="$fixture/code-server-4.146.0"
mkdir -p "$root/bin" "$root/lib/vscode/out/vs/code/browser/workbench" "$fixture/bin"
touch "$root/bin/code-server" "$root/lib/vscode/out/vs/code/browser/workbench/workbench.html"
ln -s "$(command -v node)" "$root/lib/node"
ln -s "$root/bin/code-server" "$fixture/bin/code-server"

extensions="$fixture/extensions"
calls="$fixture/calls"
# An extension whose installer logs its arguments, e.g. extension <dir> <script> <package.json fields>.
extension() {
  mkdir -p "$extensions/$1/dist"
  printf '%s\n' "$3" > "$extensions/$1/package.json"
  printf '%s\n' "$2" > "$extensions/$1/dist/install-page.js"
}
extension nyc-design.background-video-0.10.0 \
  "require('fs').appendFileSync('$calls', 'video ' + process.argv.slice(2).join(' ') + '\n'); console.log('installed');" \
  '{"codeServer":{"installPage":"./dist/install-page.js"}}'
extension other.failing-1.0.0 "process.exit(3)" '{"codeServer":{"installPage":"./dist/install-page.js"}}'
extension other.slow-1.0.0 "setTimeout(() => {}, 10000)" '{"codeServer":{"installPage":"./dist/install-page.js"}}'
extension other.escaping-1.0.0 "require('fs').appendFileSync('$calls', 'escaped\n')" '{"codeServer":{"installPage":"../other.plain-1.0.0/x.js"}}'
extension other.plain-1.0.0 "require('fs').appendFileSync('$calls', 'plain\n')" '{"main":"./dist/extension.js"}'
printf '%s\n' "require('fs').appendFileSync('$calls', 'escaped\n')" > "$extensions/other.plain-1.0.0/x.js"

output="$(CODE_SERVER_EXTENSIONS_DIR="$extensions" CODE_SERVER_USER_DATA_DIR="$fixture/user-data" CODE_SERVER_BIN="$fixture/bin/code-server" EDITOR_PAGE_SCRIPT_TIMEOUT=2 bash "$script")"
echo "$output"

chk "declared installer runs with code-server's app root and user data dir" \
  '[ "$(cat "$calls")" = "video --app-root $root/lib/vscode --user-data-dir $fixture/user-data" ]'
chk "installer output is logged" 'grep -qx "\[editor-page-scripts\] installed" <<<"$output"'
chk "a failing installer is reported, not fatal" 'grep -q "WARN other.failing-1.0.0" <<<"$output"'
chk "a slow installer is stopped at the timeout" 'grep -q "WARN other.slow-1.0.0" <<<"$output"'
chk "an installer outside its extension is refused" 'grep -q "WARN other.escaping-1.0.0: installPage" <<<"$output" && ! grep -q escaped "$calls"'
chk "an extension without an installer is left alone" '! grep -q plain "$calls"'

missing="$(CODE_SERVER_EXTENSIONS_DIR="$extensions" CODE_SERVER_BIN="$fixture/nowhere" bash "$script" || echo "exit $?")"
chk "an unexpected code-server layout is skipped" 'grep -q "unexpected code-server layout" <<<"$missing"'

[ "$failures" -eq 0 ] || { echo "$failures failed"; exit 1; }
