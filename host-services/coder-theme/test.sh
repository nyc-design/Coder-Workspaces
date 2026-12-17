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
check /coder-theme/fonts/nunito-latin-wght-normal.woff2 font/woff2 "public, max-age=31536000"
check /coder-theme/fonts/nunito-latin-ext-wght-normal.woff2 font/woff2 "public, max-age=31536000"

status=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:18080/)
[ "$status" = 404 ] || { echo "FAIL / returned $status, want 404"; exit 1; }
echo "ok / is 404"
