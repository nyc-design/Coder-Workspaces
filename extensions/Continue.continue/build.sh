#!/usr/bin/env bash
# Repackages Continue's Open VSX build for $TARGET with the code-server clipboard patch
# (continue-patch). Continue's source build is a large monorepo, so the published VSIX is patched instead.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

download_url="$(curl -sSfL "https://open-vsx.org/api/Continue/continue/$TARGET/$UPSTREAM_VERSION" | jq -r '.files.download')"
curl -sSfL -o "$work/upstream.vsix" "$download_url"
mkdir "$work/vsix"
unzip -q "$work/upstream.vsix" -d "$work/vsix"

# continue-patch looks for continue.continue-* dirs (not symlinks) under CONTINUE_EXTENSION_ROOT.
mkdir "$work/root"
mv "$work/vsix/extension" "$work/root/continue.continue-$UPSTREAM_VERSION"
output="$(CONTINUE_EXTENSION_ROOT="$work/root" "$here/continue-patch")"
mv "$work/root/continue.continue-$UPSTREAM_VERSION" "$work/vsix/extension"
echo "$output"
grep -q '^patched ' <<<"$output" || { echo "continue-patch did not patch the bundle" >&2; exit 1; }
find "$work/vsix/extension" -name '*.coder-continue-original.bak' -delete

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
