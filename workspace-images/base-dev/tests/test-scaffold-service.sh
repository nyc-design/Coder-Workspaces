#!/usr/bin/env bash
# scaffold-service (fullstack-dev's just.d): creates a service that passes its test, completes a folder that has
# only a README, depends on the shared package, and changes nothing when it runs again. Needs uv and the network.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly fragment="$repo_root/workspace-images/fullstack-dev/just.d/30-fullstack.just"
readonly T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
scaffold() { just --justfile "$fragment" scaffold-service "$@" > "$T/output" 2>&1; }

mkdir -p "$T/bin" "$T/demo/services/backend/saves_api"
# The real V-NOC binary is not installed on CI runners.
printf '#!/bin/sh\necho "$@" >> "%s"\n' "$T/vnoc-calls" > "$T/bin/vnoc"
chmod +x "$T/bin/vnoc"
export PATH="$T/bin:$PATH"
cd "$T/demo"
git init -q
echo "# my own text" > services/backend/saves_api/README.md

uv init --quiet --lib services/backend/demo_shared
cd services
description="Serves the web app's \"pages\""
scaffold client_api "$description" || fail "new service: $(cat "$T/output")"
scaffold saves_api || fail "folder with only a README: $(cat "$T/output")"
cd ..
grep -q "1 passed" "$T/output" || fail "the health test did not run: $(cat "$T/output")"
grep -qxF "show services/backend/saves_api" "$T/vnoc-calls" || fail "V-NOC was not asked about the folder"
[ "$(cat services/backend/saves_api/README.md)" = "# my own text" ] || fail "the existing README was changed"
grep -qF "$description" services/backend/client_api/README.md || fail "the description is not in the README"
for service in client_api saves_api; do
  grep -q 'demo-shared = { workspace = true }' "services/backend/$service/pyproject.toml" \
    || fail "$service does not depend on the shared package"
  [ "$(grep -c "services/backend/$service\"" pyproject.toml)" -eq 2 ] \
    || fail "$service is not in both the uv workspace and Ruff's source list: $(cat pyproject.toml)"
done

git add -A
scaffold saves_api || fail "second run: $(cat "$T/output")"
git diff --exit-code -- '*.toml' '*.py' '*.md' || fail "a second run changed files"
if scaffold ../outside; then fail "a path outside the repository was accepted"; fi

echo "PASS: scaffold-service creates, completes and repeats a service scaffold"
