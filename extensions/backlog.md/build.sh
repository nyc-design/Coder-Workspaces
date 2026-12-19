#!/usr/bin/env bash
# Builds the Backlog.md CLI (`backlog`) from upstream's source with upstream's own build script.
# patches/coder-proxy-host.patch lets `backlog browser` answer through the workspace's Coder link.
# The base-dev image installs `backlog` from this release instead of npm.
set -euo pipefail

cd "$SOURCE_DIR"

# The Bun version upstream releases with. Upstream's installer for it needs Node 26, so Bun's own installer is used.
bun_version="$(sed -n 's/^const version = "\(.*\)";$/\1/p' scripts/prepare-bun-runtime.cjs)"
test -n "$bun_version"
export BUN_INSTALL="${RUNNER_TEMP:-$(mktemp -d)}/bun-$bun_version"
curl -fsSL https://bun.sh/install | bash -s "bun-v$bun_version" > /dev/null
export PATH="$BUN_INSTALL/bin:$PATH"

bun install --frozen-lockfile
build_dir="$(mktemp -d)"
BACKLOG_BUILD_VERSION="$VERSION" BACKLOG_BUILD_OUTFILE="$build_dir/backlog" bun scripts/build.ts
"$(dirname "${BASH_SOURCE[0]}")/smoke-test.sh" "$build_dir/backlog"
tar -czf "$OUT" -C "$build_dir" backlog
