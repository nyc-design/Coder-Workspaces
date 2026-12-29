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

mkdir -p "$T/bin"
printf '#!/bin/sh\npwd\nprintf "%%s\\n" "$@"\n' > "$T/bin/uv"
chmod +x "$T/bin/uv"
(cd "$T/repo" && PATH="$T/bin:$PATH" just -g uv-sync) > "$T/uv-call"
diff -u <(printf '%s\n' "$T/repo" sync --all-packages) "$T/uv-call"

echo "guide text" > "$HOME/WORKSPACE-GUIDE.md"
printf '#!/bin/sh\necho "opened $1"\n' > "$T/bin/code"
chmod +x "$T/bin/code"
printed_guide="$(cd "$T/repo" && env -u VSCODE_IPC_HOOK_CLI PATH="$T/bin:$PATH" just -g guide)"
opened_guide="$(cd "$T/repo" && VSCODE_IPC_HOOK_CLI=/tmp/editor.sock PATH="$T/bin:$PATH" just -g guide)"

printf 'hand-written:\n    echo mine\n' > "$justfile"
bash "$INIT" >/dev/null

# refresh-secrets, run the way 04-gcp.sh runs it, against a fake gcloud.
mkdir -p "$T/bin"
cat > "$T/bin/gcloud" <<'EOF'
#!/usr/bin/env bash
[[ " $* " == *" --project $EXPECTED_PROJECT "* ]] || exit 1
case "$*" in
  "secrets list"*) printf 'API_KEY\nmy-token\n' ;;
  *--secret\ API_KEY*) printf 'value-%s' "$SECRET_VERSION" ;;
  *--secret\ my-token*) printf 'token value' ;;
esac
EOF
chmod +x "$T/bin/gcloud"
fragment="$repo_root/workspace-images/base-dev/just.d/10-base.just"
printf 'export KEEP=1\n' > "$HOME/.bashrc"
for SECRET_VERSION in 1 2; do
  project_arg=() EXPECTED_PROJECT=demo
  if [[ $SECRET_VERSION == 2 ]]; then project_arg=(other-project); EXPECTED_PROJECT=other-project; fi
  PATH="$T/bin:$PATH" GOOGLE_CLOUD_PROJECT=demo EXPECTED_PROJECT=$EXPECTED_PROJECT SECRET_VERSION=$SECRET_VERSION just --justfile "$fragment" refresh-secrets "${project_arg[@]}" >/dev/null
done
new_shell="$(bash -c 'source "$HOME/.bashrc"; echo "$KEEP|$API_KEY|$MY_TOKEN"')"

fail=0
chk() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
chk "imports every fragment"           '[ "$import_count" -eq "$(ls "$T"/fragments/*.just | wc -l)" ]'
chk "bare just -g lists recipes"       'grep -q "push +message" <<< "$recipes" && grep -q "pen-template" <<< "$recipes"'
chk "private helpers stay hidden"      '! grep -Eq "^[[:space:]]+(_shared-asset|default)([[:space:]]|$)" <<< "$recipes"'
chk "push commits in the caller repo"  '[ "$(git -C "$T/remote.git" log -1 --format=%s main)" = "$message" ]'
chk "guide prints outside an editor"   '[ "$printed_guide" = "guide text" ]'
chk "guide opens in the editor"        '[ "$opened_guide" = "opened $HOME/WORKSPACE-GUIDE.md" ]'
chk "hand-written justfile kept"       'grep -q "hand-written" "$justfile"'
chk "new shell gets refreshed secrets" '[ "$new_shell" = "1|value-2|token value" ]'
chk "secrets block written once"       '[ "$(grep -c "GCP Secrets Auto-Generated" "$HOME/.bashrc")" -eq 1 ]'

exit $fail
