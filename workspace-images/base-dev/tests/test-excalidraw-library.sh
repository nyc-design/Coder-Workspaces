#!/usr/bin/env bash
# 15-excalidraw-library.sh: the shipped libraries are added to the shared library once,
# and what the user added or deleted is kept.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly init="$repo_root/workspace-images/base-dev/init.d/15-excalidraw-library.sh"
readonly T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

export EXCALIDRAW_LIBRARY="$T/home/library.excalidrawlib"
export EXCALIDRAW_SHIPPED_DIR="$repo_root/workspace-images/base-dev/excalidraw-libraries"
failures=0
chk() {
  if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; failures=$((failures + 1)); fi
}
count() { jq '.libraryItems | length' "$EXCALIDRAW_LIBRARY"; }

shipped_count="$(jq -s '[.[].libraryItems[]] | length' "$EXCALIDRAW_SHIPPED_DIR"/*.excalidrawlib)"
chk "every shipped item has a name and its own id" 'jq -e -s "[.[].libraryItems[]] | all(.name | length > 0) and (map(.id) | unique | length) == length" "$EXCALIDRAW_SHIPPED_DIR"/*.excalidrawlib > /dev/null'

bash "$init" > /dev/null
chk "the first start adds every shipped item" '[[ "$(count)" == "$shipped_count" ]]'

# The user deletes one shipped item and adds one of their own, as the editor's Library panel does.
jq '.libraryItems |= (.[1:] + [{id: "user-item", status: "unpublished", elements: []}])' "$EXCALIDRAW_LIBRARY" > "$T/edited"
mv "$T/edited" "$EXCALIDRAW_LIBRARY"
bash "$init" > /dev/null
chk "a later start keeps the user's item and does not add the deleted item again" \
  '[[ "$(count)" == "$shipped_count" ]] && jq -e "any(.libraryItems[]; .id == \"user-item\")" "$EXCALIDRAW_LIBRARY" > /dev/null'

if [[ "$failures" -gt 0 ]]; then
  echo "$failures excalidraw library test(s) failed."
  exit 1
fi
echo "All excalidraw library tests passed."
