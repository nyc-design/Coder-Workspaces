#!/usr/bin/env bash
# install-workspace-layer: base-dev, vite-dev and fullstack-dev stack their files,
# and mcp.json holds every image's MCP servers, with later images winning on a name.
# 16-workspace-guide.sh then joins their guide.md files into ~/WORKSPACE-GUIDE.md in the same order.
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

# update-skills installs the skills.d folders on main of exactly the folders this image consists of.
mkdir -p "$T/main/Coder-Workspaces-main/workspace-images" "$T/bin" "$T/config/just" "$T/skills-home"
for folder in base-dev vite-dev fullstack esp-dev; do
  mkdir -p "$T/main/Coder-Workspaces-main/workspace-images/$folder"/{skills.d/"new-$folder",skills-install.d}
  echo "latest" > "$T/main/Coder-Workspaces-main/workspace-images/$folder/skills.d/new-$folder/SKILL.md"
done
tar -czf "$T/main.tar.gz" -C "$T/main" Coder-Workspaces-main
printf '#!/bin/sh\ncat "%s"\n' "$T/main.tar.gz" > "$T/bin/curl"
chmod +x "$T/bin/curl"
HOME="$T/skills-home" PATH="$T/bin:$PATH" \
  just --justfile "$images/base-dev/just.d/10-base.just" update-skills >/dev/null
[ "$(ls "$T/skills-home/.agents/skills" | tr '\n' ' ')" = "new-base-dev new-fullstack new-vite-dev " ] \
  || fail "update-skills installed the wrong skills: $(ls "$T/skills-home/.agents/skills")"

# guide.md is optional: cpp-dev has none, so installing it adds no part.
sh "$install" "$images/cpp-dev" 20-cpp
[ ! -e "$T/share/workspace-guide.d/20-cpp.md" ] || fail "an image without guide.md added a guide part"
mkdir "$T/home"
echo "old guide" > "$T/home/WORKSPACE-GUIDE.md"
HOME="$T/home" WORKSPACE_GUIDE_PARTS_DIR="$T/share/workspace-guide.d" \
  bash "$images/base-dev/init.d/16-workspace-guide.sh" >/dev/null
expected_headings="$(cat "$images/base-dev/guide.md" "$images/vite-dev/guide.md" "$images/fullstack-dev/guide.md" | grep '^#')"
[ "$(grep '^#' "$T/home/WORKSPACE-GUIDE.md")" = "$expected_headings" ] \
  || fail "guide parts are missing or out of order: $(cat "$T/home/WORKSPACE-GUIDE.md")"
! grep -q "old guide" "$T/home/WORKSPACE-GUIDE.md" || fail "the old guide was not replaced"

echo "PASS: install-workspace-layer stacks folders, merges MCP fragments, feeds update-skills and joins the guide"
