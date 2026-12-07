#!/usr/bin/env bash
# install-workspace-layer: base-dev, vite-dev and fullstack-dev stack their files,
# and mcp.json holds every image's MCP servers, with later images winning on a name.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly images="$repo_root/workspace-images"
readonly install="$images/base-dev/scripts/install-workspace-layer"
readonly T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
export WORKSPACE_SHARE_DIR="$T/share"

fail() { echo "FAIL: $*" >&2; exit 1; }

sh "$install" "$images/base-dev" 00-base
jq -e '.mcpServers == {}' "$T/share/workspace-mcp/mcp.json" >/dev/null \
  || fail "base-dev without fragments should give an empty mcpServers object"
[ -f "$T/share/workspace-prompts/00-base.txt" ] || fail "base prompt not installed"

sh "$install" "$images/vite-dev" 20-vite
config_path="$(jq -r '.mcpServers.playwright.env.PLAYWRIGHT_MCP_CONFIG' "$T/share/workspace-mcp/mcp.json")"
[ "$config_path" = /usr/local/share/workspace-mcp.d/playwright/config.json ] \
  || fail "unexpected Playwright config path: $config_path"
[ -f "$T/share/workspace-mcp.d/playwright/config.json" ] || fail "Playwright config file not installed"

# A later folder adds a server and overrides one with the same name.
mkdir -p "$T/fullstack"
cp -R "$images/fullstack-dev/." "$T/fullstack/"
printf '{"mcpServers": {"extra": {"command": "extra-mcp"}, "playwright": {"command": "override"}}}\n' \
  > "$T/fullstack/mcp.d/30-fullstack.json"
sh "$install" "$T/fullstack" 30-fullstack
merged="$T/share/workspace-mcp/mcp.json"
jq -e '.mcpServers.extra.command == "extra-mcp" and .mcpServers.playwright.command == "override"' "$merged" >/dev/null \
  || fail "fullstack fragment did not stack on vite: $(cat "$merged")"
[ -x "$T/share/workspace-init.d/$(ls "$images/base-dev/init.d" | grep '\.sh$' | head -1)" ] \
  || fail "init scripts are not executable"

echo "PASS: install-workspace-layer stacks folders and merges MCP fragments"
