#!/usr/bin/env bash
# Builds the patched and in-house editor extensions in extensions/<id>/.
# Used by .github/workflows/build-extensions.yaml.
#
#   ci.sh plan                          {"builds": [(id, target) rows without a published release], "releases": [one row per id]}
#   ci.sh fetch <id> <ref> <dest>       upstream source at <ref> (or the local folder) into <dest>, patches applied
#   ci.sh build <id> <target> <upstream-version> <version> <src> <out.vsix>
#
# Each extensions/<id>/extension.json has
#   "upstream": {"github": "<owner/repo>"[, "tag": "<minimum tag>" | "pin": "<tag>"]} | {"openvsx": "<publisher.name>"} | {"local": true}
#   "targets":  ["universal"] or platform targets such as ["linux-x64", "linux-arm64"]
#   "asset_type" (optional): the built file's extension, "vsix" by default; backlog.md builds a CLI as "tar.gz"
# plus optional patches/*.patch (git apply on the upstream source) and build.sh (replaces the default vsce build).
set -euo pipefail

readonly extensions_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly repository="${GITHUB_REPOSITORY:-nyc-design/Coder-Workspaces}"

config() { jq -r "$2" "$extensions_root/$1/extension.json"; }

# Newest stable upstream version and the git ref (or Open VSX version) it was built from, as "<version> <ref>".
upstream_release() {
  local id="$1" github openvsx tag minimum_tag version
  github="$(config "$id" '.upstream.github // empty')"
  openvsx="$(config "$id" '.upstream.openvsx // empty')"
  if [ -n "$github" ] && [ -n "$(config "$id" '.upstream.pin // empty')" ]; then
    # "pin" builds exactly that tag and ignores newer upstream releases, e.g. Backlog.md v1.57.4 while 2.0 is unreviewed.
    tag="$(config "$id" '.upstream.pin')"
    echo "${tag#v} $tag"
  elif [ -n "$github" ]; then
    # releases/latest never returns a draft or a pre-release.
    tag="$(gh api "repos/$github/releases/latest" --jq .tag_name)"
    # "tag" builds that release (a pre-release, say) until a stable one is at least as new,
    # e.g. v0.5.0 while the latest stable is v0.4.0; after that, stable releases are built again.
    minimum_tag="$(config "$id" '.upstream.tag // empty')"
    if [ -n "$minimum_tag" ] && [ "$(printf '%s\n' "${tag#v}" "${minimum_tag#v}" | sort -V | head -n1)" != "${minimum_tag#v}" ]; then
      tag="$minimum_tag"
    fi
    echo "${tag#v} $tag"
  elif [ -n "$openvsx" ]; then
    version="$(curl -sSfL "https://open-vsx.org/api/v2/-/query?namespaceName=${openvsx%%.*}&extensionName=${openvsx#*.}&includeAllVersions=true&size=100&sortBy=timestamp" \
      | jq -r 'first(.extensions[] | select(.preRelease == false) | .version) // empty')"
    [ -n "$version" ] || { echo "no stable Open VSX release for $openvsx" >&2; return 1; }
    echo "$version $version"
  else
    version="$(jq -r .version "$extensions_root/$id/package.json")"
    echo "$version $version"
  fi
}

# Each build of one upstream version gets a higher +coder.N, where N counts the commits that
# touched extensions/<id>. The suffix keeps it from sharing a cache dir with upstream's copy.
# A tag that exists (fetch-depth 0 checkout) or a published release means the build is done.
plan() {
  local builds=() releases=() id upstream_version ref build_number version tag runner target published
  for config_file in "$extensions_root"/*/extension.json; do
    id="$(basename "$(dirname "$config_file")")"
    read -r upstream_version ref < <(upstream_release "$id")
    build_number="$(git -C "$extensions_root" rev-list --count HEAD -- "$extensions_root/$id")"
    version="$upstream_version+coder.$build_number"
    tag="$id-v$upstream_version-coder.$build_number"
    published=false
    if git -C "$extensions_root" rev-parse -q --verify "refs/tags/$tag" > /dev/null \
      || [ "$(gh release view "$tag" --repo "$repository" --json isDraft --jq .isDraft 2>/dev/null)" = false ]; then
      published=true
    fi
    releases+=("$(jq -cn --arg id "$id" --arg version "$version" --arg tag "$tag" --argjson published "$published" \
      --argjson targets "$(config "$id" '.targets')" \
      '{id: $id, version: $version, tag: $tag, published: $published, targets: $targets}')")
    if [ "$published" = true ]; then
      echo "$tag is already published" >&2
      continue
    fi
    for target in $(config "$id" '.targets[]'); do
      runner=ubuntu-24.04
      [ "$target" = linux-arm64 ] && runner=ubuntu-24.04-arm
      builds+=("$(jq -cn --arg id "$id" --arg target "$target" --arg runner "$runner" --arg ref "$ref" \
        --arg upstream_version "$upstream_version" --arg version "$version" --arg tag "$tag" \
        --arg asset "$id-$upstream_version-coder.$build_number-$target.$(config "$id" '.asset_type // "vsix"')" \
        '{id: $id, target: $target, runner: $runner, ref: $ref, upstream_version: $upstream_version, version: $version, tag: $tag, asset: $asset}')")
    done
  done
  jq -cn --jsonargs '{builds: $ARGS.positional[0], releases: $ARGS.positional[1]}' \
    "$(printf '%s\n' "${builds[@]}" | jq -cs 'map(select(. != null))')" \
    "$(printf '%s\n' "${releases[@]}" | jq -cs 'map(select(. != null))')"
}

fetch() {
  local id="$1" ref="$2" dest="$3" github
  github="$(config "$id" '.upstream.github // empty')"
  mkdir -p "$dest"
  if [ -n "$github" ]; then
    git clone -q --depth 1 --branch "$ref" "https://github.com/$github.git" "$dest"
  elif [ "$(config "$id" '.upstream.local // false')" = true ]; then
    cp -R "$extensions_root/$id/." "$dest/"
  fi
  # A patch that no longer applies fails the build, so workspaces keep the last good release.
  for patch in "$extensions_root/$id"/patches/*.patch; do
    [ -f "$patch" ] && git -C "$dest" apply --verbose "$patch"
  done
  return 0
}

build() {
  local id="$1" target="$2" upstream_version="$3" version="$4" src="$5" out="$6"
  out="$(realpath -m "$out")"
  mkdir -p "$(dirname "$out")"
  if [ -x "$extensions_root/$id/build.sh" ]; then
    TARGET="$target" UPSTREAM_VERSION="$upstream_version" VERSION="$version" SOURCE_DIR="$src" OUT="$out" \
      "$extensions_root/$id/build.sh"
    return
  fi
  local target_args=()
  [ "$target" = universal ] || target_args=(--target "$target")
  (
    cd "$src"
    if [ -f package-lock.json ]; then npm ci --no-audit --no-fund; fi
    npm pkg set version="$version"
    npx --yes @vscode/vsce@3 package --no-dependencies "${target_args[@]}" -o "$out"
  )
}

command="$1"; shift
"$command" "$@"
