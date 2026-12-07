#!/usr/bin/env bash
# Fixture-based test for extensions installed from GitHub releases (manifest key "github"):
#   25-extensions-install.sh   lists each repo's releases once, skips drafts and pre-releases,
#                              prefers <id>-v* tags, picks the VSIX for this machine (else
#                              universal, else one with no platform in its name), checks
#                              GitHub's sha256 digest and the VSIX's own id, and records the
#                              installed version in the per-workspace pins file
#   30-extensions-activate.sh  activates that pinned version over a newer upstream copy
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly INIT="$repo_root/workspace-images/base-dev/init.d"
readonly T="$(mktemp -d)"
cleanup() {
  [ -f "$T/refresh.pid" ] && kill "$(cat "$T/refresh.pid")" 2>/dev/null || true
  rm -rf "$T"
}
trap cleanup EXIT

S="$T/shared"; W="$T/vscode-web"; M="$T/manifests"; CS="$T/code-server"; FAKE_LOG="$T/fake-log"
# Two fake API roots: curl ignores ?per_page on file:// URLs, so a repo's list is
# the file repos/<repo>/releases, and the tags endpoint needs releases/ as a dir.
API="$T/api"; TAGS_API="$T/tags-api"
mkdir -p "$S" "$W" "$M" "$CS" "$FAKE_LOG" "$T/bin" "$T/assets"

# Stand-in for the VS Code CLI installing a local VSIX: like code-server, a VSIX
# installed from a file gets a dir named <id>-<version> with no target suffix.
cat > "$T/fake-code-server" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
extensions_dir="" vsix=""
for argument in "$@"; do
  case "$argument" in
    --extensions-dir=*) extensions_dir="${argument#*=}" ;;
    --install-extension) ;;
    *) vsix="$argument" ;;
  esac
done
manifest="$(unzip -p "$vsix" extension/package.json)"
id="$(jq -r '"\(.publisher).\(.name)"' <<< "$manifest")"; version="$(jq -r .version <<< "$manifest")"
echo "$id $version $(jq -r .target <<< "$manifest")" >> "$FAKE_LOG/installs"
mkdir -p "$extensions_dir/${id,,}-$version"
printf '%s\n' "$manifest" > "$extensions_dir/${id,,}-$version/package.json"
EOF
chmod +x "$T/fake-code-server"

# uname -m reports FAKE_ARCH; curl logs each URL it is asked for.
cat > "$T/bin/uname" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = -m ]; then echo "$FAKE_ARCH"; else exec /usr/bin/uname "$@"; fi
EOF
real_curl="$(command -v curl)"
cat > "$T/bin/curl" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\${@: -1}" >> "\$FAKE_LOG/curl"
exec "$real_curl" "\$@"
EOF
chmod +x "$T/bin/uname" "$T/bin/curl"

# vsix <file> <publisher> <name> <version> <target>: a VSIX whose package.json also carries the target.
vsix() {
  mkdir -p "$T/vsix-src/extension"
  printf '{"publisher":"%s","name":"%s","version":"%s","target":"%s"}\n' "$2" "$3" "$4" "$5" > "$T/vsix-src/extension/package.json"
  (cd "$T/vsix-src" && python3 -m zipfile -c "$T/assets/$1" extension)
  rm -rf "$T/vsix-src"
}
# asset <file> [digest]: a release asset in the API's shape, with GitHub's sha256 digest unless one is given.
# The id is derived from the name because asset runs in a $(...) subshell.
asset() {
  jq -cn --arg name "$1" --arg url "file://$T/assets/$1" --argjson id "$(printf '%s' "$1" | cksum | cut -d' ' -f1)" \
    --arg digest "${2:-sha256:$(sha256sum "$T/assets/$1" | cut -d' ' -f1)}" \
    '{id: $id, name: $name, url: $url, digest: $digest}'
}
# release <tag> <published_at, or null for a draft> <prerelease> <asset json>...
release() {
  jq -cn --arg tag "$1" --argjson published "$2" --argjson prerelease "$3" \
    '{tag_name: $tag, draft: ($published == null), published_at: $published, prerelease: $prerelease, assets: $ARGS.positional}' --jsonargs "${@:4}"
}
# releases <owner/repo>: stdin's releases, in any order.
releases() { mkdir -p "$API/repos/$1"; jq -s . > "$API/repos/$1/releases"; }

vsix continue-new-linux-x64.vsix Continue continue 9.9.9+coder.1 linux-x64
vsix continue-linux-x64.vsix Continue continue 1.2.3+coder.10 linux-x64
vsix continue-linux-arm64.vsix Continue continue 1.2.3+coder.10 linux-arm64
vsix continue-old-linux-x64.vsix Continue continue 1.2.3+coder.9 linux-x64
vsix themes.vsix nyc-design neils-themes 0.0.8+coder.2 universal
vsix background-video-0.2.0.vsix nyc-design background-video 0.2.0 none
vsix tampered.vsix tampered ext 1.0.0 universal
vsix impostor.vsix someone-else ext 1.0.0 universal
vsix pinned-1.0.0.vsix pinned ext 1.0.0 none
# Only a VSIX for another machine: an aarch64 workspace must install nothing.
vsix x64only-linux-x64.vsix x64 only 1.0.0 linux-x64

# One repo releasing several extensions under <id>-v<version> tags, listed out
# of publish order: an older build first, then a draft and a pre-release that
# must be skipped, then the current builds.
{
  release Continue.continue-v1.2.3-coder.9 '"2026-01-01T00:00:00Z"' false "$(asset continue-old-linux-x64.vsix)"
  release Continue.continue-v9.9.9-coder.1 null false "$(asset continue-new-linux-x64.vsix)"
  release Continue.continue-v9.9.8-coder.1 '"2026-03-01T00:00:00Z"' true "$(asset continue-new-linux-x64.vsix)"
  release nyc-design.neils-themes-v0.0.8-coder.2 '"2026-01-15T00:00:00Z"' false "$(asset themes.vsix)"
  release Continue.continue-v1.2.3-coder.10 '"2026-02-01T00:00:00Z"' false "$(asset continue-linux-x64.vsix)" "$(asset continue-linux-arm64.vsix)"
} | releases own/multi
# A repo releasing one extension under plain version tags, with vsce's default VSIX name.
release v0.2.0 '"2026-01-01T00:00:00Z"' false "$(asset background-video-0.2.0.vsix)" | releases solo/background
release v1.0.0 '"2026-01-01T00:00:00Z"' false "$(asset tampered.vsix sha256:0000000000000000000000000000000000000000000000000000000000000000)" | releases bad/digest
release v1.0.0 '"2026-01-01T00:00:00Z"' false "$(asset impostor.vsix)" | releases wrong/id
release v1.0.0 '"2026-01-01T00:00:00Z"' false "$(asset x64only-linux-x64.vsix)" | releases x64/only
# A pinned tag is read from the tags endpoint.
mkdir -p "$TAGS_API/repos/pinned/ext/releases/tags"
release v1.0.0 '"2026-01-01T00:00:00Z"' false "$(asset pinned-1.0.0.vsix)" > "$TAGS_API/repos/pinned/ext/releases/tags/v1.0.0"

# Already in the shared cache: a NEWER upstream Continue (a code-server UI update
# promoted by 30, or a project manifest).
mkdir -p "$S/continue.continue-1.3.0-linux-x64"
echo '{"version":"1.3.0"}' > "$S/continue.continue-1.3.0-linux-x64/package.json"

cat > "$M/10-base.json" <<'EOF'
{"shared": [], "github": {
  "Continue.continue": "own/multi",
  "nyc-design.neils-themes": "own/multi",
  "nyc-design.background-video": "solo/background",
  "tampered.ext": "bad/digest",
  "someone.ext": "wrong/id",
  "x64.only": "x64/only"
}}
EOF

PINS="$T/home/github-pins"
export PATH="$T/bin:$PATH" FAKE_LOG FAKE_ARCH=x86_64 \
  MANIFEST_DIR="$M" SHARED_EXTENSIONS_DIR="$S" VSCODE_WEB_EXTENSIONS_DIR="$W" \
  CODE_SERVER_BIN="$T/fake-code-server" VSCODE_WEB_BIN="$T/absent" \
  EXTENSIONS_CODE_SERVER_VSCODE_VERSION=1.138.0 \
  EXTENSIONS_GITHUB_API_URL="file://$API" EXTENSIONS_GITHUB_PINS_FILE="$PINS"

fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
count() { [ -f "$1" ] && grep -c -- "$2" "$1" || echo 0; }

echo "===== install (x86_64) ====="
install_out="$(bash "$INIT/25-extensions-install.sh" 2>&1)"; echo "$install_out"
chk "install: own/multi listed once"        '[ "$(count "$FAKE_LOG/curl" "repos/own/multi/releases")" -eq 1 ]'
chk "install: x64 asset, draft/pre skipped" 'grep -qx "Continue.continue 1.2.3+coder.10 linux-x64" "$FAKE_LOG/installs"'
chk "install: universal asset"              'grep -qx "nyc-design.neils-themes 0.0.8+coder.2 universal" "$FAKE_LOG/installs"'
chk "install: VSIX with no platform name"   'grep -qx "nyc-design.background-video 0.2.0 none" "$FAKE_LOG/installs"'
chk "install: sha256 mismatch refused"      '! grep -q "^tampered" "$FAKE_LOG/installs" && grep -q "does not match GitHub" <<< "$install_out"'
chk "install: wrong id refused"             '! grep -q "^someone-else" "$FAKE_LOG/installs" && grep -q "is someone-else.ext, not someone.ext" <<< "$install_out"'
chk "install: pins written"                 '[ "$(cat "$PINS")" = "$(printf "%s\n" continue.continue@1.2.3+coder.10 nyc-design.background-video@0.2.0 nyc-design.neils-themes@0.0.8+coder.2 x64.only@1.0.0)" ]'

echo "===== install again: recorded assets count as cached ====="
again_out="$(bash "$INIT/25-extensions-install.sh" 2>&1)"; echo "$again_out"
chk "cached: reported"                      '[ "$(grep -c "already in cache" <<< "$again_out")" -eq 4 ]'
chk "cached: not downloaded again"          '[ "$(count "$FAKE_LOG/curl" "/assets/continue-linux-x64.vsix")" -eq 1 ]'
chk "cached: CLI not invoked again"         '[ "$(wc -l < "$FAKE_LOG/installs")" -eq 4 ]'

echo "===== install (aarch64, fresh cache) ====="
mkdir -p "$T/shared-arm"
SHARED_EXTENSIONS_DIR="$T/shared-arm" FAKE_ARCH=aarch64 EXTENSIONS_GITHUB_PINS_FILE="$T/arm-pins" \
  bash "$INIT/25-extensions-install.sh" > /dev/null 2>&1
chk "install: arm64 asset for aarch64"      'grep -qx "Continue.continue 1.2.3+coder.10 linux-arm64" "$FAKE_LOG/installs"'
chk "install: no x64 VSIX on aarch64"      '[ "$(grep -c "^x64.only" "$FAKE_LOG/installs")" -eq 1 ]'

echo "===== pinned tag ====="
mkdir -p "$T/pinned-manifests"
echo '{"github": {"pinned.ext": "pinned/ext@v1.0.0"}}' > "$T/pinned-manifests/10.json"
MANIFEST_DIR="$T/pinned-manifests" EXTENSIONS_GITHUB_API_URL="file://$TAGS_API" EXTENSIONS_GITHUB_PINS_FILE="$T/pinned-pins" \
  bash "$INIT/25-extensions-install.sh" > /dev/null 2>&1
chk "pinned: the tag's VSIX"                'grep -qx "pinned.ext 1.0.0 none" "$FAKE_LOG/installs" && grep -qx "pinned.ext@1.0.0" "$T/pinned-pins"'

echo "===== GitHub unreachable: last pins kept ====="
unreachable_rc=0
unreachable_out="$(EXTENSIONS_GITHUB_API_URL="file://$T/absent" bash "$INIT/25-extensions-install.sh" 2>&1)" || unreachable_rc=$?
echo "$unreachable_out"
chk "unreachable: exits 0"                  '[ "$unreachable_rc" -eq 0 ] && grep -q "could not list releases of own/multi" <<< "$unreachable_out"'
chk "unreachable: pins kept"                'grep -qx "continue.continue@1.2.3+coder.10" "$PINS"'

echo "===== activate ====="
export WORKSPACES_ROOT="$T/workspaces" CODE_SERVER_EXTENSIONS_DIR="$CS" \
  VSCODE_WEB_EDITOR_EXTENSIONS_DIR="$T/vscode-web-editor" EXTENSIONS_VSCODE_WEB_VSCODE_VERSION=1.138.0 \
  VSCODE_SERVER_EXTENSIONS_DIR="$T/vscode-server" CURSOR_SERVER_EXTENSIONS_DIR="$T/cursor-server" \
  EXTENSIONS_VSCODE_SERVER_VSCODE_VERSION= EXTENSIONS_CURSOR_SERVER_VSCODE_VERSION= \
  CODER_WORKSPACE_OWNER_NAME=nyc-design CODER_WORKSPACE_NAME=GithubWs \
  EXTENSIONS_LEASE_REFRESH_PIDFILE="$T/refresh.pid" EXTENSIONS_LEASE_REFRESH_INTERVAL=1h \
  EXTENSIONS_ACTIVATE_OK_MARKER="$T/activate.ok"
bash "$INIT/30-extensions-activate.sh"
chk "activate: GitHub build over newer upstream" '[ -L "$CS/continue.continue-1.2.3+coder.10" ] && [ ! -e "$CS/continue.continue-1.3.0-linux-x64" ]'
chk "activate: vscode-web gets it too"      '[ -L "$T/vscode-web-editor/continue.continue-1.2.3+coder.10" ]'
chk "activate: other GitHub ids linked"     '[ -L "$CS/nyc-design.neils-themes-0.0.8+coder.2" ] && [ -L "$CS/nyc-design.background-video-0.2.0" ]'

echo "===== prune keeps what is active ====="
bash "$INIT/31-extensions-prune.sh"
chk "prune: active GitHub build kept"       '[ -d "$S/continue.continue-1.2.3+coder.10" ] && [ -d "$S/_github" ]'

exit $fail
