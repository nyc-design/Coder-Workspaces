#!/usr/bin/env bash
# scaffold-service (python-shared's just.d): creates a service that passes its test, completes a folder that has
# only a README, depends on the shared package, and changes nothing when it runs again. Needs uv and the network.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly fragment="$repo_root/workspace-images/python-shared/just.d/25-python.just"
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

# The Testing pane runs every package from its own folder, and other settings of the project stay.
[ "$(jq -r '."python-envs.pythonProjects"[].path' .vscode/settings.json | tr '\n' ' ')" = \
  "services/backend/client_api services/backend/demo_shared services/backend/saves_api " ] \
  || fail "the Testing pane does not list every package: $(cat .vscode/settings.json)"
jq '. + {"editor.tabSize": 2}' .vscode/settings.json > "$T/settings" && cp "$T/settings" .vscode/settings.json

git add -A
scaffold saves_api || fail "second run: $(cat "$T/output")"
git diff --exit-code -- '*.toml' '*.py' '*.md' '*.json' || fail "a second run changed files"
printf '{\n  // my comment\n}\n' > .vscode/settings.json
if just --justfile "$fragment" testing-pane > "$T/output" 2>&1; then fail "a settings file with comments was accepted"; fi
grep -q "saves_api" "$T/output" || fail "the list to paste was not printed: $(cat "$T/output")"
grep -q "my comment" .vscode/settings.json || fail "the settings file with comments was changed"
if scaffold ../outside; then fail "a path outside the repository was accepted"; fi

echo "PASS: scaffold-service creates, completes and repeats a service scaffold"
