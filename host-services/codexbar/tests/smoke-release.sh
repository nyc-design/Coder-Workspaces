#!/usr/bin/env bash
# Exercise the exact pinned Linux CLI on a native CI runner, without credentials.
# This is a release smoke test, not a build/publish of the host image.
set -euo pipefail
service="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pin() { sed -n "s/^ARG $1=//p" "$service/Dockerfile"; }
version="$(pin CODEXBAR_VERSION)"
case "$(uname -m)" in
  x86_64) platform=x86_64; sha="$(pin CODEXBAR_SHA256_AMD64)" ;;
  aarch64|arm64) platform=aarch64; sha="$(pin CODEXBAR_SHA256_ARM64)" ;;
  *) echo "Unsupported native architecture" >&2; exit 1 ;;
esac
tmp="$(mktemp -d)"
pid=
cleanup() {
  if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
asset="CodexBarCLI-v${version}-linux-musl-${platform}.tar.gz"
curl --fail --silent --show-error --location --retry 3 \
  "https://github.com/steipete/CodexBar/releases/download/v${version}/${asset}" \
  -o "$tmp/$asset"
printf '%s  %s\n' "$sha" "$tmp/$asset" | sha256sum -c -
mkdir -p "$tmp/release" "$tmp/home"
tar -xzf "$tmp/$asset" -C "$tmp/release"
test "$(cat "$tmp/release/VERSION")" = "$version"
export HOME="$tmp/home"
export CODEXBAR_CONFIG="$tmp/config.json"
export CODEX_HOME="$HOME/.codex"
export CLAUDE_CONFIG_DIR="$HOME/.claude"
export CODEXBAR_DASHBOARD_TOKEN="codexbar-ci-not-a-real-secret"
cp "$service/config.json" "$CODEXBAR_CONFIG"
"$tmp/release/codexbar" config validate --format json
"$tmp/release/codexbar" serve --host 127.0.0.1 --port 18082 \
  --allow-plain-http --identity redacted >"$tmp/server.log" 2>&1 &
pid=$!
ready=false
for _ in {1..30}; do
  if curl -fsS --max-time 2 http://127.0.0.1:18082/health >/dev/null 2>&1; then
    ready=true; break
  fi
  if ! kill -0 "$pid" 2>/dev/null; then break; fi
  sleep 1
done
if [[ "$ready" != true ]]; then cat "$tmp/server.log" >&2; exit 1; fi
node --input-type=module <<'JS'
import assert from 'node:assert/strict';
const base = 'http://127.0.0.1:18082/dashboard/v1/snapshot?detail=shell';
const headers = { Authorization: 'Bearer ' + process.env.CODEXBAR_DASHBOARD_TOKEN };
async function request(url, options = {}) {
  return fetch(url, { ...options, signal: AbortSignal.timeout(15000) });
}
assert.equal((await request(base)).status, 401);
async function snapshot(url) {
  const r = await request(url, { headers });
  assert.equal(r.status, 200, await (r.ok ? Promise.resolve('') : r.text()));
  return r.json();
}
const all = await snapshot(base);
assert.deepEqual(all.providers.map(p => p.id).sort(), ['alibabatokenplan', 'claude', 'codex']);
for (const id of ['alibabatokenplan', 'alibaba-token-plan', 'claude', 'codex']) {
  const result = await snapshot(base + '&provider=' + id);
  assert.deepEqual(result.providers.map(p => p.id), [id === 'alibaba-token-plan' ? 'alibabatokenplan' : id]);
}
console.log('Native CodexBar dashboard shell and provider aliases passed');
JS
