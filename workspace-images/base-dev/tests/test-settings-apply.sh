#!/usr/bin/env bash
# 26-settings-apply.sh: keybindings from every manifest are joined in file name order and
# refreshed in code-server's keybindings.json on every run, and the user's own are kept after them.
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

assert_commands() {
  local expected="$1" actual
  actual="$(jq -r 'map(.command) | join(",")' "$scratch/user/keybindings.json")"
  [ "$actual" = "$expected" ] || { echo "FAIL: expected $expected, got $actual"; exit 1; }
}

# The user's shortcut is kept after the defaults, with VS Code's comments and trailing commas.
# A default the user deleted ("second") comes back.
cat > "$scratch/user/keybindings.json" <<'JSONC'
// Place your key bindings in this file
[
  {"key": "cmd+shift+w", "command": "first"},
  /* mine */
  {"key": "cmd+u", "command": "mine", "args": {"url": "https://example.com/*a*/", "text": "say \"hi\", ]"}},
]
JSONC
run_apply
assert_commands first,second,mine
jq -e '.[2].args == {"url": "https://example.com/*a*/", "text": "say \"hi\", ]"}' "$scratch/user/keybindings.json" > /dev/null

# A default that changed in the manifest replaces its old version, and a removed one goes away.
echo '{"keybindings": [{"key": "cmd+shift+w", "command": "first-changed"}]}' > "$scratch/manifests/10-base.json"
echo '{"user": {"a": 1}}' > "$scratch/manifests/20-child.json"
run_apply
assert_commands first-changed,mine

# Nothing changed, so the file and the comment in it are left as they are.
sed -i '1i // my note' "$scratch/user/keybindings.json"
run_apply
[ "$(head -1 "$scratch/user/keybindings.json")" = "// my note" ] || { echo "FAIL: unchanged keybindings.json was rewritten"; exit 1; }

# A file that cannot be parsed is left alone.
echo '[{"key": ' > "$scratch/user/keybindings.json"
run_apply 2> /dev/null
[ "$(cat "$scratch/user/keybindings.json")" = '[{"key": ' ] || { echo "FAIL: broken keybindings.json was overwritten"; exit 1; }

# An empty file gets the defaults.
: > "$scratch/user/keybindings.json"
run_apply
assert_commands first-changed

echo "PASS: settings-apply refreshes default keybindings and keeps the user's own"

# The board reads the Markdown preview setting from the editor hosting it.
cp "$(dirname "$script")/../settings.d/10-base.json" "$scratch/manifests/10-base.json"
run_apply
for editor in machine-cs machine-web; do
  jq -e '.["markdown.preview.frontMatter"] == "hide"' "$scratch/$editor/settings.json" >/dev/null
done
echo "PASS: both editors hide V-NOC metadata in Markdown previews"

# "cmd" is the Windows key outside a Mac, so each "cmd" shortcut needs an entry without "cmd" that
# runs the same command with the same arguments. Entries that remove a default ("-command") do not count.
unmatched="$(jq -r '.keybindings | map(select(.command | startswith("-") | not))
  | map({mac: (.key | contains("cmd")), action: {command, args}, not_mac: ((.when // "") | contains("!isMac"))})
  | map(select(.mac).action) as $mac | map(select(.mac | not) | select(.not_mac).action) as $other
  | (($mac - $other) + ($other - $mac))[].command' "$scratch/manifests/10-base.json")"
[ -z "$unmatched" ] || { echo "FAIL: shortcuts missing for a Mac, or for Windows and Linux: $unmatched"; exit 1; }
echo "PASS: every default shortcut works on Mac, Windows and Linux"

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
