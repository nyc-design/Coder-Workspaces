#!/usr/bin/env bash
# 26-settings-apply.sh: keybindings from every manifest are joined in file name order and
# written to code-server's keybindings.json once; a file that already exists is left alone.
set -euo pipefail

readonly script="$(cd "$(dirname "${BASH_SOURCE[0]}")/../init.d" && pwd)/26-settings-apply.sh"
readonly scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

mkdir "$scratch/manifests"
echo '{"keybindings": [{"key": "cmd+shift+w", "command": "first"}]}' > "$scratch/manifests/10-base.json"
echo '{"keybindings": [{"key": "cmd+k", "command": "second"}], "user": {"a": 1}}' > "$scratch/manifests/20-child.json"

run_apply() {
  MANIFEST_DIR="$scratch/manifests" \
    CODE_SERVER_USER_SETTINGS="$scratch/user/settings.json" \
    CODE_SERVER_MACHINE_SETTINGS="$scratch/machine-cs/settings.json" \
    VSCODE_WEB_MACHINE_SETTINGS="$scratch/machine-web/settings.json" \
    CODE_SERVER_USER_KEYBINDINGS="$scratch/user/keybindings.json" \
    bash "$script" > /dev/null
}

run_apply
commands="$(jq -r 'map(.command) | join(",")' "$scratch/user/keybindings.json")"
[ "$commands" = "first,second" ] || { echo "FAIL: expected first,second, got $commands"; exit 1; }

# A keybindings.json the user already has, with VS Code's comment header, is not touched.
printf '// my own\n[]\n' > "$scratch/user/keybindings.json"
run_apply
[ "$(head -1 "$scratch/user/keybindings.json")" = "// my own" ] || { echo "FAIL: existing keybindings.json was overwritten"; exit 1; }

echo "PASS: settings-apply writes keybindings once"

# The board reads the Markdown preview setting from the editor hosting it.
cp "$(dirname "$script")/../settings.d/10-base.json" "$scratch/manifests/10-base.json"
run_apply
for editor in machine-cs machine-web; do
  jq -e '.["markdown.preview.frontMatter"] == "hide"' "$scratch/$editor/settings.json" >/dev/null
done
echo "PASS: both editors hide V-NOC metadata in Markdown previews"

# "${env:NAME}" takes the variable's value, and the setting is left out when the variable is not set.
# VS Code's own variables, such as ${branch}, are left as they are.
COMMIT_MESSAGE_API_KEY=test-key run_apply
for editor in machine-cs machine-web; do
  jq -e '.["commit-genie.apiKey"] == "test-key"' "$scratch/$editor/settings.json" >/dev/null
  [ "$(stat -c %a "$scratch/$editor/settings.json")" = 600 ] || { echo "FAIL: $editor settings are readable by others"; exit 1; }
done
unset COMMIT_MESSAGE_API_KEY
run_apply
jq -e 'has("commit-genie.apiKey") | not' "$scratch/machine-cs/settings.json" >/dev/null
jq -e '.["betterWorktrees.worktreePathTemplate"] | contains("${branch}")' "$scratch/machine-cs/settings.json" >/dev/null
echo "PASS: settings-apply fills machine settings from environment variables"
