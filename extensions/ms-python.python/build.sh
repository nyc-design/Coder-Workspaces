#!/usr/bin/env bash
# Repackages the Python extension's Open VSX build for $TARGET so that it searches for tests only when
# the user clicks refresh in the Testing pane. Upstream also searches when a window opens, when an
# environment changes and after a save. Each search starts one pytest per project at the same time,
# which fills every CPU for seconds in a repository with many services, and no setting turns it off.
set -euo pipefail

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

download_url="$(curl -sSfL "https://open-vsx.org/api/ms-python/python/$TARGET/$UPSTREAM_VERSION" | jq -r '.files.download')"
curl -sSfL -o "$work/upstream.vsix" "$download_url"
mkdir "$work/vsix"
unzip -q "$work/upstream.vsix" -d "$work/vsix"

# The refresh button records when it was clicked, and every search passes through
# discoverAllProjectsInWorkspace, which returns at once unless that click was under five seconds ago.
# The build fails when upstream changes this code, so workspaces keep the last good release.
python3 - "$work/vsix/extension/out/client/extension.js" <<'PYTHON'
import sys
from pathlib import Path

bundle = Path(sys.argv[1])
code = bundle.read_text(encoding="utf-8")
for original, addition in (
    (".testController.refreshHandler=e=>(", "this.testSearchRequestedAt=Date.now(),"),
    ("async discoverAllProjectsInWorkspace(e){", "if(!(Date.now()-this.testSearchRequestedAt<5000))return;"),
):
    if code.count(original) != 1:
        sys.exit(f"expected one '{original}' in extension.js, found {code.count(original)}")
    code = code.replace(original, original + addition)
bundle.write_text(code, encoding="utf-8")
PYTHON
node --check "$work/vsix/extension/out/client/extension.js"

# The version must match in package.json and the VSIX manifest; the upstream signature no longer applies.
jq --arg version "$VERSION" '.version = $version' "$work/vsix/extension/package.json" > "$work/package.json"
mv "$work/package.json" "$work/vsix/extension/package.json"
sed -i -E "0,/(<Identity [^>]*Version=\")[^\"]*/s//\1$VERSION/" "$work/vsix/extension.vsixmanifest"
grep -q "Version=\"$VERSION\"" "$work/vsix/extension.vsixmanifest"
rm -f "$work/vsix"/.signature*

rm -f "$OUT"
# python3 -m zipfile keeps the entries relative ([Content_Types].xml, extension.vsixmanifest, extension/).
cd "$work/vsix"
mapfile -t entries < <(ls -A)
python3 -m zipfile -c "$OUT" "${entries[@]}"
