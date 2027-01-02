#!/usr/bin/env bash
# Offline integration tests: only scratch copies and isolated homes are modified.
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly fixture_root="$(mktemp -d)"
trap 'rm -rf "$fixture_root"' EXIT

mkdir -p "$fixture_root/prompts" "$fixture_root/image-skills/bundled"
cp "$repo_root/workspace-images/base-dev/system_prompt.txt" "$fixture_root/prompts/00-base.txt"
printf 'Image prompt\n' > "$fixture_root/prompts/20-image.txt"
cp "$fixture_root/prompts/00-base.txt" "$fixture_root/expected-prompt"
printf '\nImage prompt\n' >> "$fixture_root/expected-prompt"
printf 'Bundled skill\n' > "$fixture_root/image-skills/bundled/SKILL.md"

readonly outline="$repo_root/workspace-images/base-dev/skills.d/implementation-outline"
cp -R "$outline" "$fixture_root/image-skills/"

# Rewrite baked-in inputs in scratch copies, never in the source or live paths.
sed "s|/usr/local/share/workspace-prompts|$fixture_root/prompts|g" \
  "$repo_root/workspace-images/base-dev/init.d/11-agent-prompts.sh" \
  > "$fixture_root/prompts.sh"
sed -e "s|/usr/local/share/workspace-skills.d|$fixture_root/image-skills|g" \
  -e "s|/usr/local/share/workspace-skills-install.d|$fixture_root/no-install-lists|g" \
  "$repo_root/workspace-images/base-dev/init.d/13-agent-skills.sh" \
  > "$fixture_root/skills.sh"

for scenario in fresh preserved legacy; do
  home="$fixture_root/$scenario"
  mkdir -p "$home/.qwen"
  if [[ "$scenario" == preserved ]]; then
    printf 'User prompt\n' > "$home/.qwen/QWEN.md"
    mkdir -p "$home/.qwen/skills/bundled"
    printf 'User skill\n' > "$home/.qwen/skills/bundled/SKILL.md"
  elif [[ "$scenario" == legacy ]]; then
    ln -s "$home/missing-prompt" "$home/.qwen/QWEN.md"
    ln -s "$home/.agents/skills" "$home/.qwen/skills"
  fi

  for run in 1 2; do
    env HOME="$home" BASH_ENV=/dev/null bash "$fixture_root/prompts.sh" > "$fixture_root/prompts.log" 2>&1 || {
      cat "$fixture_root/prompts.log"; exit 1;
    }
    env HOME="$home" BASH_ENV=/dev/null bash "$fixture_root/skills.sh" > "$fixture_root/skills.log" 2>&1 || {
      cat "$fixture_root/skills.log"; exit 1;
    }
    cmp "$fixture_root/expected-prompt" "$home/.coder/AGENTS.md"
    for command in 'vnoc init --markers off' 'vnoc doc read' 'vnoc check'; do
      [[ $(grep -Fo "$command" "$home/.coder/AGENTS.md" | wc -l) -eq 1 ]] || {
        printf 'FAIL: expected one occurrence of %s in the published prompt\n' "$command"; exit 1;
      }
    done
    cmp "$fixture_root/image-skills/bundled/SKILL.md" "$home/.agents/skills/bundled/SKILL.md"
    for file in SKILL.md logic-review.md examples.md; do
      cmp "$outline/$file" "$home/.coder/skills/implementation-outline/$file"
    done
    for provider in .claude/CLAUDE.md .codex/AGENTS.md .gemini/GEMINI.md .qwen/QWEN.md; do
      if [[ "$scenario" == preserved && "$provider" == .qwen/QWEN.md ]]; then
        [[ ! -L "$home/$provider" ]]
        [[ "$(cat "$home/$provider")" == 'User prompt' ]]
      else
        [[ "$(readlink "$home/$provider")" == "$home/.coder/AGENTS.md" ]]
        cmp "$fixture_root/expected-prompt" "$home/$provider"
      fi
    done
    for provider in .claude .codex .gemini .qwen .coder; do
      [[ -d "$home/$provider/skills" && ! -L "$home/$provider/skills" ]]
      if [[ "$scenario" == preserved && "$provider" == .qwen ]]; then
        [[ ! -L "$home/$provider/skills/bundled" ]]
        [[ "$(cat "$home/$provider/skills/bundled/SKILL.md")" == 'User skill' ]]
      else
        [[ "$(readlink "$home/$provider/skills/bundled")" == "$home/.agents/skills/bundled" ]]
      fi
    done

    if [[ "$run" == 1 ]]; then
      # Reruns must remove only stale canonical links, preserving user entries.
      ln -s "$home/.agents/skills/removed" "$home/.qwen/skills/stale"
      ln -s "$home/unrelated-missing" "$home/.qwen/skills/external"
      printf 'Keep regular file\n' > "$home/.qwen/skills/notes"
      # Also exercise a regular-file collision with an incoming bundled skill.
      mkdir -p "$home/.agents/skills/notes"
      printf 'Canonical notes\n' > "$home/.agents/skills/notes/SKILL.md"
      # A bad existing link for a current skill must be refreshed on rerun.
      ln -s "$home/unrelated-missing" "$home/.qwen/skills/notes-link"
      mkdir -p "$home/.agents/skills/notes-link"
      printf 'Canonical link\n' > "$home/.agents/skills/notes-link/SKILL.md"
    else
      [[ ! -e "$home/.qwen/skills/stale" && ! -L "$home/.qwen/skills/stale" ]]
      [[ "$(readlink "$home/.qwen/skills/external")" == "$home/unrelated-missing" ]]
      [[ ! -L "$home/.qwen/skills/notes" ]]
      [[ "$(cat "$home/.qwen/skills/notes")" == 'Keep regular file' ]]
      [[ "$(readlink "$home/.qwen/skills/notes-link")" == "$home/.agents/skills/notes-link" ]]
      [[ -f "$home/.qwen/skills/notes-link/SKILL.md" ]]
    fi
  done
  printf 'PASS: %s prompt/skills publishing and rerun\n' "$scenario"
done

# The home volume survives a restart: a changed skill is replaced, a dropped one is
# removed, and a skill the user installed stays.
home="$fixture_root/restart"
run_skills() { env HOME="$home" BASH_ENV=/dev/null bash "$fixture_root/skills.sh" > "$fixture_root/skills.log" 2>&1; }
skills="$home/.agents/skills"
mkdir -p "$fixture_root/image-skills/dropped" "$skills/mine" "$skills/bundled"
printf 'Dropped\n' > "$fixture_root/image-skills/dropped/SKILL.md"
printf 'Mine\n' > "$skills/mine/SKILL.md"
printf 'Old version\n' > "$skills/bundled/SKILL.md"
printf 'Old extra file\n' > "$skills/bundled/old.md"
run_skills
cmp "$fixture_root/image-skills/bundled/SKILL.md" "$skills/bundled/SKILL.md"
[[ ! -e "$skills/bundled/old.md" && -f "$skills/dropped/SKILL.md" ]]
rm -r "$fixture_root/image-skills/dropped"
run_skills
[[ ! -e "$skills/dropped" && ! -L "$home/.coder/skills/dropped" ]]
[[ "$(cat "$skills/mine/SKILL.md")" == Mine ]]
! grep -q 'updated skill' "$fixture_root/skills.log"
printf 'PASS: a restart replaces changed skills and removes dropped ones\n'

# A noninteractive CLI may still drain stdin. It must not consume the next
# manifest entry from the installer's read loop.
mkdir -p "$fixture_root/bin" "$fixture_root/install-lists"
printf '["likec4-dsl", "archify"]\n' > "$fixture_root/install-lists/10-base.json"
cat > "$fixture_root/bin/skills" <<'MOCK'
#!/usr/bin/env bash
set -eu
[[ "$1" == list ]] && exit 0
[[ "$1" == add ]]
cat >/dev/null
mkdir -p "$HOME/.agents/skills/$2"
printf 'Mock skill\n' > "$HOME/.agents/skills/$2/SKILL.md"
MOCK
chmod +x "$fixture_root/bin/skills"
sed "s|$fixture_root/no-install-lists|$fixture_root/install-lists|g" \
  "$fixture_root/skills.sh" > "$fixture_root/cli-skills.sh"
env HOME="$fixture_root/cli-home" PATH="$fixture_root/bin:$PATH" BASH_ENV=/dev/null \
  bash "$fixture_root/cli-skills.sh" > "$fixture_root/cli-skills.log" 2>&1
for skill in likec4-dsl archify; do
  [[ -f "$fixture_root/cli-home/.agents/skills/$skill/SKILL.md" ]] || {
    printf 'FAIL: manifest entry %s skipped\n' "$skill"; exit 1;
  }
  for provider in .claude .codex .gemini .qwen .coder; do
    [[ -f "$fixture_root/cli-home/$provider/skills/$skill/SKILL.md" ]]
  done
done
printf 'PASS: CLI stdin cannot consume later manifest entries\n'
printf 'All agent tools init tests passed.\n'
