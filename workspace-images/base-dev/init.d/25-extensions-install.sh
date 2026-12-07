#!/usr/bin/env bash
# Install (or refresh) extensions declared in any
# /usr/local/share/workspace-extensions.d/*.json manifest. Four install targets:
#
#   - "shared"            -> /home/coder/.vscode-extensions/shared      (OpenVSX, used by both editors)
#   - "shared_marketplace" -> /home/coder/.vscode-extensions/shared      (native Marketplace VSIX, code-server compatible)
#   - "github"            -> /home/coder/.vscode-extensions/shared      (a VSIX attached to a GitHub release)
#   - "vscode_web_only"   -> /home/coder/.vscode-extensions/vscode-web  (Marketplace, vscode-web only)
#
# Both target dirs are host-bound (workspace-runtime mounts), so installs
# persist across workspaces. Manifests may pin a version with `<id>@<ver>` or
# leave it unpinned. Behavior:
#
#   - Pinned (`<id>@<ver>`): install only if `<dir>/<id>-<ver>-*/` is absent.
#     The manifest pin always wins -- if the user updated via the UI to a
#     different version, the activate step (30) promotes that real dir into
#     the shared cache, then this script re-asserts the pin on the next start.
#
#   - Unpinned (`<id>`): query the relevant registry (OpenVSX for shared,
#     Marketplace for shared_marketplace and vscode_web_only) for the latest version, then install
#     only if `<dir>/<id>-<latest>-*/` is absent. One HTTP call per unpinned
#     id; no install if we're already current.
#
#   - GitHub ("github": {"<id>": "<owner>/<repo>[@<tag>]"}): the newest
#     published, non-prerelease release of the repo (or the given tag) that has
#     a VSIX for this machine: `*<target>*.vsix`, else `*universal*.vsix`, else a
#     VSIX with no architecture in its name. A repo that releases several
#     extensions (this one, for extensions/<id>) tags them `<id>-v<version>`,
#     and only those tags are considered for <id>. The VSIX is checked against
#     GitHub's sha256 digest and its package.json id, and the installed version
#     is written to GITHUB_PINS_FILE, which 30-extensions-activate.sh treats as
#     a pin, so an upstream copy of the same id (editor UI update, Open VSX)
#     never replaces it.
#
# Older versions of the same id are NEVER uninstalled here; other workspaces
# may still reference them. Cleanup is handled by 31-extensions-prune.sh,
# which runs after 30-extensions-activate.sh has recorded this workspace's
# lease and only removes versions no workspace on the host is leasing.

set -euo pipefail

log() { printf '[extensions-install] %s\n' "$*"; }

MANIFEST_DIR="${MANIFEST_DIR:-/usr/local/share/workspace-extensions.d}"
SHARED_DIR="${SHARED_EXTENSIONS_DIR:-/home/coder/.vscode-extensions/shared}"
VSCODE_WEB_DIR="${VSCODE_WEB_EXTENSIONS_DIR:-/home/coder/.vscode-extensions/vscode-web}"
CODE_SERVER="${CODE_SERVER_BIN:-/opt/code-server/bin/code-server}"
VSCODE_WEB="${VSCODE_WEB_BIN:-/opt/vscode-web/bin/code-server}"
# code-server's VS Code version, for `engines.vscode` checks. Empty disables them.
CODE_SERVER_VSCODE_VERSION="${EXTENSIONS_CODE_SERVER_VSCODE_VERSION-$(jq -r '.version // empty' "$(dirname "$(dirname "$CODE_SERVER")")"/lib/code-server-*/lib/vscode/package.json 2>/dev/null | sort -V | tail -n1)}"
CODE_SERVER_VSCODE_VERSION="${CODE_SERVER_VSCODE_VERSION%%-*}"
GITHUB_API_URL="${EXTENSIONS_GITHUB_API_URL:-https://api.github.com}"
# Per workspace (not in the shared cache), and kept across restarts so a start
# that cannot reach GitHub still activates the version it installed last time.
GITHUB_PINS_FILE="${EXTENSIONS_GITHUB_PINS_FILE:-$HOME/.cache/workspace-extensions/github-pins}"

if [ ! -d "$MANIFEST_DIR" ]; then
  log "no manifest dir at $MANIFEST_DIR; nothing to install"
  exit 0
fi

if ! command -v jq > /dev/null 2>&1; then
  log "jq not available; cannot parse manifests" >&2
  exit 0
fi

mkdir -p "$SHARED_DIR" "$VSCODE_WEB_DIR"

# Seconds to wait for another workspace's install before going ahead unlocked.
INSTALL_LOCK_TIMEOUT="${EXTENSIONS_INSTALL_LOCK_TIMEOUT:-180}"

# with_install_lock <dir> <command...>
#   Run the command while holding <dir>'s install lock.
#
# Both caches are shared by every workspace on the host, and the VS Code CLI
# does no locking of its own: it extracts into a temp dir inside the cache,
# renames that into place and rewrites <dir>/extensions.json. Two workspaces
# installing the same version at once made the second rename fail with
# ENOTEMPTY, after both had downloaded it.
#
# The kernel drops a flock when its holder exits, so a workspace that is killed
# mid-install leaves no stale lock. The timeout only covers a holder that
# hangs; the install then goes ahead unlocked, which is the behaviour from
# before the lock existed.
with_install_lock() {
  local dir="$1" lock_fd rc=0
  shift
  if ! command -v flock > /dev/null 2>&1; then
    "$@"
    return
  fi

  exec {lock_fd}> "$dir/.install.lock"
  if ! flock -w "$INSTALL_LOCK_TIMEOUT" "$lock_fd"; then
    log "install lock on $dir still held after ${INSTALL_LOCK_TIMEOUT}s; installing without it"
  fi
  # The descriptor is closed for the command so that nothing the CLI leaves
  # running can keep the lock; the shell's own copy holds it until released.
  "$@" {lock_fd}>&- || rc=$?
  exec {lock_fd}>&-
  return "$rc"
}

# The ?(...) pattern in has_version needs extglob when the function is parsed.
shopt -s extglob

# Does `<dir>/<id>-<ver>-*/` or `<dir>/<id>-<ver>/` exist (case-insensitive on id)?
# A VSIX installed from a file gets no target suffix, e.g. `continue.continue-1.2.3+coder.4`.
has_version() {
  local dir="$1" id_lc ver
  id_lc="$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')"
  ver="$3"
  shopt -s nullglob nocaseglob
  local hits=("$dir"/${id_lc}-${ver}?(-*)/)
  shopt -u nocaseglob
  [ "${#hits[@]}" -gt 0 ]
}

# Resolve the version to install from OpenVSX for `<publisher>.<name>`.
#
# Prefers the newest STABLE release. OpenVSX's `latest` alias is not always a
# stable one: biomejs.biome publishes nightlies under CalVer versions (e.g.
# 2026.8.190716) that carry BOTH the `latest` and `pre-release` aliases, so
# reading `.version` off the namespace endpoint silently tracked nightly
# builds. The v2 query endpoint exposes a per-version `preRelease` flag.
#
# `sortBy=timestamp` matters: the default list order is not chronological (it
# sorts CalVer strings above semver ones), so "first entry with preRelease ==
# false" only means "newest stable" once the list is ordered by publish time.
#
# Extensions with no stable release in the queried window fall back to the
# `latest` alias, i.e. today's behaviour. eamodio.gitlens is the live example:
# every one of its last 100 OpenVSX publishes is an insiders build, and its
# newest stable is far enough back that pinning to it would be a downgrade.
#
# stderr is dropped: extensions we publish ourselves (e.g. nyc-design.*) are not
# on OpenVSX, so curl prints a raw `curl: (22) ... 404` that looks like a
# failure. The caller already logs a clear "could not resolve latest version"
# line and falls back to installing unpinned.
#
# A release is also skipped when its `engines.vscode` asks for a newer VS Code
# than this image's code-server: the newest release of an extension can be
# ahead of code-server (github.vscode-pull-request-github 0.174.0 needs 1.144),
# and code-server installs an explicitly versioned extension anyway and then
# disables it as incompatible.
latest_openvsx() {
  local id="$1" pub name ver
  pub="${id%%.*}"; name="${id#*.}"

  ver="$(curl -sSfL --max-time 10 \
    "https://open-vsx.org/api/v2/-/query?namespaceName=${pub}&extensionName=${name}&includeAllVersions=true&size=100&sortBy=timestamp" 2>/dev/null \
    | jq -r --arg have "$CODE_SERVER_VSCODE_VERSION" '
        def nums: [scan("[0-9]+|x")] | .[0:3] | map(if . == "x" then 0 else tonumber end);
        def runs_here:
          if $have == "" then true
          else ((.engines.vscode // "") | nums) as $want
            | ($want | length) < 2 or $want <= ($have | nums)
          end;
        first(.extensions[]? | select(.preRelease == false) | select(runs_here) | .version) // empty' 2>/dev/null)"

  if [ -z "$ver" ]; then
    ver="$(curl -sSfL --max-time 10 "https://open-vsx.org/api/${pub}/${name}" 2>/dev/null \
      | jq -r '.version // empty' 2>/dev/null)"
    # stderr: this function's stdout is captured by the caller as the version.
    if [ -n "$ver" ]; then
      log "[openvsx] $id has no stable release; falling back to latest ($ver)" >&2
    fi
  fi

  printf '%s' "$ver"
}

# Query VS Code Marketplace metadata for `<publisher>.<name>`.
# flags=914 (0x382): IncludeVersions|IncludeAssetUri|IncludeVersionProperties|ExcludeNonValidated|IncludeLatestVersionOnly
marketplace_versions() {
  local id="$1"
  curl -sSfL --max-time 10 \
    -H 'Accept: application/json;api-version=3.0-preview.1' \
    -H 'Content-Type: application/json' \
    -X POST 'https://marketplace.visualstudio.com/_apis/public/gallery/extensionquery' \
    -d "{\"filters\":[{\"criteria\":[{\"filterType\":7,\"value\":\"${id}\"}]}],\"flags\":914}" 2>/dev/null
}

latest_marketplace() {
  marketplace_versions "$1" | jq -r '.results[0].extensions[0].versions[0].version // empty' 2>/dev/null
}

marketplace_target_platform() {
  case "$(uname -m)" in
    x86_64|amd64) printf 'linux-x64' ;;
    aarch64|arm64) printf 'linux-arm64' ;;
    *) return 1 ;;
  esac
}

# Print the latest native Marketplace VSIX as `<version>\t<url>`.
marketplace_targeted_vsix() {
  local id="$1" target
  target="$(marketplace_target_platform)" || {
    log "[shared-marketplace] unsupported architecture $(uname -m) for $id"
    return 1
  }

  marketplace_versions "$id" | jq -r --arg target "$target" '
    .results[0].extensions[0].versions[]
    | select(.targetPlatform == $target)
    | . as $version
    | ($version.files[] | select(.assetType == "Microsoft.VisualStudio.Services.VSIXPackage") | .source) as $url
    | "\($version.version)\t\($url)"
  ' 2>/dev/null | head -n1
}

# install_extension <bin> <dir> <spec> <label> <resolver>
#   spec: "id" or "id@ver"
#   resolver: command that prints latest version when spec is unpinned
install_extension() {
  local bin="$1" dir="$2" spec="$3" label="$4" resolver="$5"
  [ -z "$spec" ] && return 0
  if [ ! -x "$bin" ]; then
    log "[$label] skip $spec (binary $bin not present)"
    return 0
  fi

  local id ver
  if [[ "$spec" == *"@"* ]]; then
    id="${spec%@*}"; ver="${spec#*@}"
  else
    id="$spec"; ver=""
    ver="$("$resolver" "$id" || true)"
    if [ -z "$ver" ]; then
      log "[$label] could not resolve latest version for $id; trying install anyway"
    fi
  fi

  if [ -n "$ver" ] && has_version "$dir" "$id" "$ver"; then
    log "[$label] ok $id@$ver (already in cache)"
    return 0
  fi

  with_install_lock "$dir" install_resolved_extension "$bin" "$dir" "$id" "$ver" "$label"
}

# install_resolved_extension <bin> <dir> <id> <ver> <label>
#   Runs under the install lock. The cache is checked again first: the
#   workspace that held the lock may have just installed this version.
install_resolved_extension() {
  local bin="$1" dir="$2" id="$3" ver="$4" label="$5" rc

  if [ -n "$ver" ] && has_version "$dir" "$id" "$ver"; then
    log "[$label] ok $id@$ver (installed by another workspace)"
    return 0
  fi

  local install_spec="$id"
  [ -n "$ver" ] && install_spec="$id@$ver"

  if "$bin" --extensions-dir="$dir" --install-extension "$install_spec" > /tmp/ext-install.log 2>&1; then
    log "[$label] ok $install_spec (installed)"
  else
    rc=$?
    log "[$label] FAILED $install_spec (exit $rc)"
    sed 's/^/    /' /tmp/ext-install.log
  fi
}

# Install the current-architecture Marketplace VSIX into the shared cache so
# code-server can activate it through its normal shared-cache symlink farm.
install_marketplace_targeted_extension() {
  local bin="$1" dir="$2" spec="$3"
  [ -z "$spec" ] && return 0
  if [ ! -x "$bin" ]; then
    log "[shared-marketplace] skip $spec (binary $bin not present)"
    return 0
  fi

  local id requested_ver resolved version url
  if [[ "$spec" == *"@"* ]]; then
    id="${spec%@*}"; requested_ver="${spec#*@}"
  else
    id="$spec"; requested_ver=""
  fi
  resolved="$(marketplace_targeted_vsix "$id" || true)"
  if [ -z "$resolved" ]; then
    log "[shared-marketplace] could not resolve targeted Marketplace VSIX for $id"
    return 0
  fi
  IFS=$'\t' read -r version url <<< "$resolved"
  if [ -n "$requested_ver" ] && [ "$requested_ver" != "$version" ]; then
    log "[shared-marketplace] requested $id@$requested_ver but Marketplace exposes $version for this target"
    return 0
  fi
  if has_version "$dir" "$id" "$version"; then
    log "[shared-marketplace] ok $id@$version (already in cache)"
    return 0
  fi

  with_install_lock "$dir" install_targeted_vsix shared-marketplace "$bin" "$dir" "$id" "$version" "$url"
}

# install_targeted_vsix <label> <bin> <dir> <id> <version> <url>
#   Runs under the install lock, download included, so a workspace waiting on
#   the lock finds the version in the cache instead of downloading it again.
install_targeted_vsix() {
  local label="$1" bin="$2" dir="$3" id="$4" version="$5" url="$6" vsix rc

  if has_version "$dir" "$id" "$version"; then
    log "[$label] ok $id@$version (installed by another workspace)"
    return 0
  fi

  # The VS Code CLI only treats an argument as a local package when it ends in
  # .vsix; without the suffix it resolves the path as a Marketplace extension ID
  # and fails with "Extension '<path>' not found".
  vsix="$(mktemp /tmp/extension-vsix.XXXXXX.vsix)"
  if ! curl -sSfL --max-time 120 -o "$vsix" "$url"; then
    log "[$label] FAILED downloading $id@$version"
    rm -f "$vsix"
    return 0
  fi
  if "$bin" --extensions-dir="$dir" --install-extension "$vsix" > /tmp/ext-install.log 2>&1; then
    log "[$label] ok $id@$version (installed VSIX)"
  else
    rc=$?
    log "[$label] FAILED $id@$version (exit $rc)"
    sed 's/^/    /' /tmp/ext-install.log
  fi
  rm -f "$vsix"
}

# GitHub API call; GH_TOKEN (or GITHUB_TOKEN) raises the 60/hour anonymous
# limit, which every workspace on the VM shares, and reaches private repos.
github_curl() {
  local token="${GH_TOKEN:-${GITHUB_TOKEN:-}}" auth=()
  [ -n "$token" ] && auth=(-H "Authorization: Bearer $token")
  curl -sSfL --max-time 120 -H 'X-GitHub-Api-Version: 2022-11-28' "${auth[@]}" "$@"
}

# Release lists are fetched once per repo (and tag) per run, because several
# ids can come from one repo. load_github_releases sets github_releases_json,
# not stdout, so the cache survives (a $(...) call would run in a subshell).
declare -A github_releases_cache=()
github_releases_json=""
load_github_releases() {
  local repo="$1" tag="$2" key="$1@$2" url
  if [ -z "${github_releases_cache[$key]+set}" ]; then
    url="$GITHUB_API_URL/repos/$repo/releases?per_page=100"
    [ -n "$tag" ] && url="$GITHUB_API_URL/repos/$repo/releases/tags/$tag"
    github_releases_cache[$key]="$(github_curl "$url" 2>/dev/null | jq -c 'if type == "array" then . else [.] end' 2>/dev/null || true)"
  fi
  github_releases_json="${github_releases_cache[$key]}"
}

# Pins from earlier runs stay for ids whose release cannot be read this time.
declare -A github_pins=()
declare -A github_seen=()
if [ -f "$GITHUB_PINS_FILE" ]; then
  while IFS= read -r pin; do
    if [[ "$pin" == *@* ]]; then github_pins["${pin%%@*}"]="${pin#*@}"; fi
  done < "$GITHUB_PINS_FILE"
fi

# shared/_github/<asset id> records "<id>\t<version>" for each installed VSIX,
# so a start finds the asset in the cache without downloading it again.
github_cached_version() {
  local dir="$1" id="$2" record="$3" recorded_id version
  [ -f "$record" ] || return 1
  IFS=$'\t' read -r recorded_id version < "$record"
  [ "${recorded_id,,}" = "${id,,}" ] && has_version "$dir" "$id" "$version" || return 1
  printf '%s' "$version"
}

# install_github_vsix <bin> <dir> <id> <record> <url> <digest> <label>
#   Runs under the install lock, so a workspace that waited on it finds the
#   record written by the workspace that held it.
install_github_vsix() {
  local bin="$1" dir="$2" id="$3" record="$4" url="$5" digest="$6" label="$7" vsix manifest_id version rc
  github_cached_version "$dir" "$id" "$record" > /dev/null && return 0

  # The CLI only takes a local package whose name ends in .vsix.
  vsix="$(mktemp /tmp/extension-vsix.XXXXXX.vsix)"
  if ! github_curl -H 'Accept: application/octet-stream' -o "$vsix" "$url"; then
    log "[github] FAILED downloading $label"
    rm -f "$vsix"; return 0
  fi
  if [[ "$digest" == sha256:* ]] && ! printf '%s  %s\n' "${digest#sha256:}" "$vsix" | sha256sum -c --status; then
    log "[github] FAILED $label (sha256 does not match GitHub's digest)"
    rm -f "$vsix"; return 0
  fi
  IFS=$'\t' read -r manifest_id version < <(unzip -p "$vsix" extension/package.json 2>/dev/null \
    | jq -r '"\(.publisher).\(.name)\t\(.version)"' 2>/dev/null || true)
  if [ "${manifest_id,,}" != "${id,,}" ] || [ -z "$version" ]; then
    log "[github] FAILED $label (the VSIX is ${manifest_id:-not an extension}, not $id)"
    rm -f "$vsix"; return 0
  fi
  if has_version "$dir" "$id" "$version"; then
    log "[github] ok $id@$version from $label (already in cache)"
  elif "$bin" --extensions-dir="$dir" --install-extension "$vsix" > /tmp/ext-install.log 2>&1; then
    log "[github] ok $id@$version from $label (installed)"
  else
    rc=$?
    log "[github] FAILED $id@$version from $label (exit $rc)"
    sed 's/^/    /' /tmp/ext-install.log
    rm -f "$vsix"; return 0
  fi
  rm -f "$vsix"
  mkdir -p "$(dirname "$record")"
  printf '%s\t%s\n' "$id" "$version" > "$record"
}

# install_github_extension <bin> <dir> <id> <owner/repo[@tag]>
install_github_extension() {
  local bin="$1" dir="$2" id="$3" source="$4" repo tag="" target selected release_tag asset_id asset_name url digest record version
  [ -n "$id" ] || return 0
  github_seen["${id,,}"]=1
  if [ ! -x "$bin" ]; then
    log "[github] skip $id (binary $bin not present)"
    return 0
  fi
  repo="${source%%@*}"
  [[ "$source" == *@* ]] && tag="${source#*@}"

  load_github_releases "$repo" "$tag"
  if [ -z "$github_releases_json" ]; then
    log "[github] could not list releases of $repo; $id keeps ${github_pins[${id,,}]:-no} pinned version"
    return 0
  fi
  target="$(marketplace_target_platform || true)"
  selected="$(jq -r --arg id "${id,,}-v" --arg target "${target:-none}" '
    # Newest published first: created_at is the tagged commit'"'"'s date, so two
    # builds made from one commit would tie on it.
    [.[] | select((.draft | not) and (.prerelease | not))] | sort_by(.published_at // "") | reverse
    | . as $releases
    | [$releases[] | select(.tag_name | ascii_downcase | startswith($id))] as $own
    | first((if ($own | length) > 0 then $own else $releases end)[]
        | .tag_name as $tag
        | [.assets[] | select(.name | ascii_downcase | endswith(".vsix"))] as $vsix
        | (first($vsix[] | select(.name | contains($target)))
           // first($vsix[] | select(.name | contains("universal")))
           // first($vsix[] | select(.name | test("x64|arm64|armhf|ia32|darwin|win32|alpine|-web") | not)))
        | [$tag, .id, .name, .url, (.digest // "")] | @tsv) // empty' <<< "$github_releases_json" 2>/dev/null || true)"
  if [ -z "$selected" ]; then
    log "[github] no $id VSIX for ${target:-$(uname -m)} in the releases of $source"
    return 0
  fi
  IFS=$'\t' read -r release_tag asset_id asset_name url digest <<< "$selected"

  record="$dir/_github/$asset_id"
  if version="$(github_cached_version "$dir" "$id" "$record")"; then
    log "[github] ok $id@$version from $repo $release_tag (already in cache)"
  else
    with_install_lock "$dir" install_github_vsix "$bin" "$dir" "$id" "$record" "$url" "$digest" "$repo $release_tag $asset_name"
    version="$(github_cached_version "$dir" "$id" "$record")" || return 0
  fi
  github_pins["${id,,}"]="$version"
}

write_github_pins() {
  local id
  mkdir -p "$(dirname "$GITHUB_PINS_FILE")"
  for id in "${!github_seen[@]}"; do
    [ -n "${github_pins[$id]:-}" ] && printf '%s@%s\n' "$id" "${github_pins[$id]}"
  done | sort > "$GITHUB_PINS_FILE"
}

shopt -s nullglob
manifests=("$MANIFEST_DIR"/*.json)
if [ ${#manifests[@]} -eq 0 ]; then
  log "no *.json manifests in $MANIFEST_DIR"
  exit 0
fi

for manifest in "${manifests[@]}"; do
  log "reading $(basename "$manifest")"

  while IFS= read -r spec; do
    install_extension "$CODE_SERVER" "$SHARED_DIR" "$spec" "shared" latest_openvsx
  done < <(jq -r '(.shared // [])[]' "$manifest")

  while IFS= read -r spec; do
    install_marketplace_targeted_extension "$CODE_SERVER" "$SHARED_DIR" "$spec"
  done < <(jq -r '(.shared_marketplace // [])[]' "$manifest")

  while IFS=$'\t' read -r id source; do
    install_github_extension "$CODE_SERVER" "$SHARED_DIR" "$id" "$source"
  done < <(jq -r '(.github // {}) | to_entries[] | "\(.key)\t\(.value)"' "$manifest")

  while IFS= read -r spec; do
    install_extension "$VSCODE_WEB" "$VSCODE_WEB_DIR" "$spec" "vscode-web" latest_marketplace
  done < <(jq -r '(.vscode_web_only // [])[]' "$manifest")
done

write_github_pins
log "done"
