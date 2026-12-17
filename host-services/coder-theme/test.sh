#!/usr/bin/env bash
# Build the coder-theme image and check that it serves the theme and the font
# with the MIME types and cache headers that Coder's page needs.
set -euo pipefail
cd "$(dirname "$0")"

docker build -q -t coder-theme:test . >/dev/null
container=$(docker run -d -p 127.0.0.1:18080:80 coder-theme:test)
trap 'docker rm -f "$container" >/dev/null' EXIT
sleep 1

check() {
  local path=$1 want_type=$2 want_cache=$3 headers
  headers=$(curl -fsS -D - -o /dev/null "http://127.0.0.1:18080$path")
  grep -qi "^content-type: $want_type" <<<"$headers" || { echo "FAIL $path content-type"; echo "$headers"; exit 1; }
  grep -qi "^cache-control: $want_cache" <<<"$headers" || { echo "FAIL $path cache-control"; echo "$headers"; exit 1; }
  echo "ok $path"
}

check /coder-theme/theme.css text/css no-cache
check /coder-theme/theme.js "\(application\|text\)/javascript" no-cache

# theme.css is built from base.css plus every theme, so both must be in it.
css=$(curl -fsS http://127.0.0.1:18080/coder-theme/theme.css)
grep -q '#coder-theme-switcher' <<<"$css" || { echo "FAIL theme.css lacks base.css"; exit 1; }
for theme_file in site/themes/*.css; do
  theme_id=$(basename "$theme_file" .css)
  grep -q "data-coder-theme=\"$theme_id\"" <<<"$css" || { echo "FAIL theme.css lacks $theme_id"; exit 1; }
  grep -q "id: \"$theme_id\"" site/theme.js || { echo "FAIL theme.js THEMES lacks $theme_id"; exit 1; }
done
echo "ok theme.css has base.css and every theme"
for font_file in site/fonts/*.css; do
  font_id=$(basename "$font_file" .css)
  grep -q "fonts/$font_id-latin-wght-normal.woff2" <<<"$css" || { echo "FAIL theme.css lacks $font_id"; exit 1; }
  grep -q "id: \"$font_id\"" site/theme.js || { echo "FAIL theme.js FONTS lacks $font_id"; exit 1; }
done
echo "ok theme.css has every font"
for woff in site/fonts/*.woff2; do
  check "/coder-theme/fonts/$(basename "$woff")" font/woff2 "public, max-age=31536000"
done

status=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:18080/)
[ "$status" = 404 ] || { echo "FAIL / returned $status, want 404"; exit 1; }
echo "ok / is 404"
