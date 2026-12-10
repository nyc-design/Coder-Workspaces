#!/usr/bin/env bash
# scripts/vnoc: the wrapper on PATH runs the newest vnoc binary an editor has,
# passes its arguments on, and fails clearly when the extension is missing.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly WRAPPER="$repo_root/workspace-images/base-dev/scripts/vnoc"
readonly T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

fake_extension() {
  mkdir -p "$1/bin"
  printf '#!/usr/bin/env bash\necho "%s $*"\n' "$2" > "$1/bin/vnoc"
  chmod +x "$1/bin/vnoc"
}

fake_extension "$T/editor/vnoc.vnoc-0.4.0+coder.2" "0.4.0"
fake_extension "$T/editor/vnoc.vnoc-0.5.0+coder.3" "0.5.0"
fake_extension "$T/editor/vnoc.vnoc-0.10.0+coder.1" "0.10.0"
fake_extension "$T/shared/vnoc.vnoc-0.3.0" "0.3.0"

# The newest version wins by version order (0.10.0 is after 0.5.0), and the arguments are passed on.
output="$(VNOC_EXTENSION_DIRS="$T/empty:$T/editor:$T/shared" bash "$WRAPPER" tour list)"
[ "$output" = "0.10.0 tour list" ] || { echo "FAIL: expected the newest binary, got: $output"; exit 1; }

# A later folder is used when the earlier ones have no copy.
output="$(VNOC_EXTENSION_DIRS="$T/empty:$T/shared" bash "$WRAPPER" --version)"
[ "$output" = "0.3.0 --version" ] || { echo "FAIL: expected the shared copy, got: $output"; exit 1; }

# With no copy anywhere the wrapper exits 127 and says why.
status=0
message="$(VNOC_EXTENSION_DIRS="$T/empty" bash "$WRAPPER" 2>&1)" || status=$?
[ "$status" = "127" ] || { echo "FAIL: expected exit 127, got $status"; exit 1; }
grep -q "not installed" <<< "$message" || { echo "FAIL: no reason given: $message"; exit 1; }

echo "PASS: vnoc wrapper"
