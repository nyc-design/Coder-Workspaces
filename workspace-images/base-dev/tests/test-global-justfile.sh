#!/usr/bin/env bash
# 14-global-justfile.sh: the generated global justfile imports every image's
# just.d fragments, and its recipes run in the caller's directory.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly INIT="$repo_root/workspace-images/base-dev/init.d/14-global-justfile.sh"
readonly T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/fragments" "$T/home" "$T/repo" "$T/remote.git"
cp "$repo_root"/workspace-images/*/just.d/*.just "$T/fragments/"
export HOME="$T/home" XDG_CONFIG_HOME="$T/config" JUST_FRAGMENT_DIR="$T/fragments"
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

bash "$INIT"
justfile="$XDG_CONFIG_HOME/just/justfile"
import_count="$(grep -c '^import ' "$justfile")"
recipes="$(cd "$T/repo" && just -g)"

git init -q --bare "$T/remote.git"
git -C "$T/repo" init -q
git -C "$T/repo" remote add origin "$T/remote.git"
echo hello > "$T/repo/file.txt"
message="it's a \"quoted\" \$HOME message"
git -C "$T/repo" checkout -q -b main
git -C "$T/repo" config push.autoSetupRemote true
(cd "$T/repo" && just -g push "$message" >/dev/null 2>&1)

printf 'hand-written:\n    echo mine\n' > "$justfile"
bash "$INIT" >/dev/null

fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
chk "imports every fragment"           '[ "$import_count" -eq "$(ls "$T"/fragments/*.just | wc -l)" ]'
chk "bare just -g lists recipes"       'grep -q "push +message" <<< "$recipes" && grep -q "pencil-template" <<< "$recipes"'
chk "private helpers stay hidden"      '! grep -q "_shared-asset\|default" <<< "$recipes"'
chk "push commits in the caller repo"  '[ "$(git -C "$T/remote.git" log -1 --format=%s main)" = "$message" ]'
chk "hand-written justfile kept"       'grep -q "hand-written" "$justfile"'

exit $fail
