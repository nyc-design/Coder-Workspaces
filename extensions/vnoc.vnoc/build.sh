#!/usr/bin/env bash
# Builds V-NOC from its upstream source with upstream's own packaging script.
# Upstream publishes no linux-arm64 VSIX; patches/linux-arm64.patch adds that target to scripts/package.mjs.
set -euo pipefail

cd "$SOURCE_DIR"

# The root and each driver pin their own Rust toolchain (rust-toolchain.toml), as upstream's CI setup installs them.
command -v rustup > /dev/null || { curl -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain none --profile minimal; }
export PATH="$HOME/.cargo/bin:$PATH"
rustup toolchain install
for driver in drivers/*/; do (cd "$driver" && rustup toolchain install); done

# pnpm at the version in package.json's packageManager field. GitHub's runners have no ~/.local/bin yet.
mkdir -p "$HOME/.local/bin"
corepack enable --install-directory "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"
pnpm install --frozen-lockfile

jq --arg version "$VERSION" '.version = $version' extension/package.json > extension/package.json.new
mv extension/package.json.new extension/package.json

node scripts/package.mjs --target "$TARGET"
mv "vnoc-$TARGET.vsix" "$OUT"
