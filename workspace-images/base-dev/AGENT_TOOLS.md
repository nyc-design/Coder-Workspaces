# Agent tools and diagram skills

## Installed tools

The base image uses Node 22 (approved upgrade from Node 20) and includes:

- Qwen Code `0.27.2` (`qwen`), via the existing npm-global prefix.
- Bailian CLI `2.0.0` (`bl`, also `bailian`), the official `modelstudioai/cli` npm package. Its tarball is checksum-verified; lifecycle hooks are disabled to avoid downloading mutable wiki/skills content into root's home during image build. Registry dependency ranges remain upstream-managed.

No login, usage polling or inference request runs during build/startup. Secrets are not in the image. Qwen is the coding harness; Bailian is a management/usage companion, not its replacement.

## Persistence and first login

The runtime module mounts host `/home/ubuntu/secrets/.qwen` and `.bailian` into the matching `/home/coder/` paths, like the existing Codex/Claude mounts. These are shared read/write across workspaces on the host: configuration, login/logout, and token refresh affect other workspaces. Avoid simultaneous login/config changes. Restrict host directories to the workspace user (mode 0700) and credential files to 0600; never commit or log their contents.

Before deploying the template, provision the two host directories with the same UID/GID as the existing `.codex`/`.claude` directories. Docker-created root-owned directories can prevent first login. Do not replace populated directories or existing credentials.

### Qwen: international Alibaba Token Plan

Run `qwen`, then `/auth` → Alibaba ModelStudio → Token Plan → Singapore (International). Enter the key privately in that flow and select models available to your subscription. Run `/doctor` and `/model` inside Qwen to inspect setup. No model is preselected or guessed by workspace init.

The Token Plan endpoint is:

```text
https://token-plan.ap-southeast-1.maas.aliyuncs.com/compatible-mode/v1
```

Configuration lives in `~/.qwen/settings.json`. For noninteractive setup, follow the upstream authentication guide's `modelProviders.openai` entry with this `baseUrl`, the chosen model ID and `envKey: BAILIAN_TOKEN_PLAN_API_KEY`; store its secret in Qwen's own configuration, not global `OPENAI_*` shell variables. Those generic variables could reroute other clients. Do not substitute mainland China, Coding Plan, or standard pay-as-you-go endpoints.

`~/.qwen/QWEN.md` links to our canonical prompt, and `~/.qwen/skills` receives canonical per-skill links. Existing regular user files/directories are preserved. No credentials means Qwen needs first-run setup, not that workspace startup should fail.

### Bailian: international console session

Bailian persists auth/profiles in `~/.bailian/config.json` (`BAILIAN_CONFIG_DIR` can override the directory). For usage access, sign in yourself:

```sh
bl auth login --console --console-site international
bl auth status --output json
bl usage token-plan --console-region ap-southeast-1 --console-site international --output json
```

The pinned Bailian 2.0.0 usage command queries Personal/Solo rolling-window usage only; it does not fetch Team credit pools. Team subscriptions need a console-cookie source configured in the host's CodexBar service (or a separately verified future CLI implementation). Do not treat a successful personal response as Team usage.

Run browser login from an interactive session and follow the CLI's instructions. Console login may create an ordinary API key if needed; it does not configure your subscription inference endpoint. We do not run it automatically. Qwen's Token Plan inference key and Bailian's console usage session are separate credentials. Missing auth is reported noninteractively by `bl auth status`; successful status alone does not prove Token Plan usage authorization. Avoid `--verbose` for credential-bearing calls.

### Usage dashboard

Usage for Codex, Claude and the Alibaba Token Plan is shown by the host's CodexBar service (`host-services/codexbar/`), linked as the "AI Usage" workspace app. Workspaces do not ship the `codexbar` CLI. The host reads the Alibaba plan through the same shared `bl` login, so `bl auth login --console` from any workspace is what keeps it signed in. Qwen Cloud is a separate provider; do not select it merely because the coding harness is Qwen Code.

## Diagram skills

`skills-install.d/10-base.json` targets only upstream `likec4-dsl` and `archify` directories. Startup installs them using the existing skills CLI into `~/.agents/skills`, then publishes provider links. Upstream skill sources track main, like other existing CLI-managed skills; they are not pinned image snapshots and startup needs network access. Installer failures warn rather than fail workspace startup—check the init log if a skill is absent.

- `likec4-modeling`: our modeling conventions, referring to upstream `likec4-dsl` for syntax and to `implementation-outline` for turning sequence detail views into code.
- `implementation-outline`: our outline-first process for non-trivial functions (step comments in the body, agreed with the user before the code is written). Local skill in `skills.d/`, referenced from the base prompt. Its stage markers (`STUB`, `OUTLINED`, `IMPLEMENTED`, `REVIEWED`) are registered as TodoForge tags in the machine block of `settings.d/10-base.json`; keep the two lists the same.
- `archify`: diagrams and one-page explainers as self-contained HTML. Upstream makes explainer pages unasked by default; the base prompt carries upstream's `[archify explainer: on-demand]` rules line, so it is used only when the user invokes it. It does not replace maintained LikeC4 architecture models.

## Review skills and editor commands

Four local skills in `skills.d/` cover reviewing an agent's work. Each is used only when the user asks for it, with one exception: once a repository has a `.walkthrough/` folder, agents keep the walkthroughs covering code they change up to date without being asked (one line in the base prompt points at the skill for this).

- `walkthrough`: writes a step-by-step record of a change to `.walkthrough/<date>-<slug>.yaml`, played back in the Agent Walkthrough extension, and keeps an index in `.walkthrough/README.md`. The files are committed so they can be searched later for why something was built a certain way. The file format is upstream's (`mepolabs/agent-walkthrough`); the copy is local because upstream writes one after every session and has no naming, summary or index rules.
- `showme` and `highlight`: the user did not follow an explanation, attaches the workspace they are working in to the chat, and invokes one of the two. The agent then goes through the unclear part one point per turn, marking the exact lines in the user's editor. `showme` uses the ShowMe extension (comment bubbles, files side by side, diagrams, notes); `highlight` uses the Code Walkthrough extension (one highlighted range).
- `code-review`: a fresh agent reviews another agent's PR, commit or range read-only, verifies the author's claims, asks whether the overall approach is the simplest and most DRY way to the goal, runs the tests and reports findings by severity with `path:line` evidence. It posts to GitHub only when asked, and never approves. It is local because the upstream review skills we looked at (`mattpocock/skills`, Gemini CLI's `code-reviewer`, `SpillwaveSolutions/pr-reviewer-skill`) do not check our conventions: maintained libraries over hand-written code, `AGENTS.md`, walkthroughs and outline comments.

The skills call two commands baked into the image, `showme` and `highlight` (`scripts/`, tested by `tests/test-editor-commands.sh`). Both reach an editor window only inside the workspace they run in.

- `showme <tool> [JSON]` starts the MCP bridge that ships inside the ShowMe extension, makes one call and exits. ShowMe is off in every new window until the user clicks its status bar item; nothing should script around that.
- `highlight` posts to the Code Walkthrough extension's server on `127.0.0.1:8771`. That server has no authentication, so do not share the port in Coder. If 8771 is taken, for example by a second editor window on the same workspace, the extension moves to another port and `highlight` does not follow it. Do not run the extension's "Install Claude Code Integration" command; the skill replaces it.

Coder Agents discovers the canonical catalog through the existing `CODER_AGENT_EXP_SKILLS_DIRS` template environment. Skills become available after workspace attachment/startup, not in workspace-less central chats. Skills that must work without a workspace (agentmemory, workspace creation, Mac development) are organization skills in `coder-agents-config/skills/`; see "Skill levels" in that directory's README. Full skill bodies are loaded on demand rather than copied into the central system prompt. `ARCHIFY_UPDATE_CHECK_DISABLED=1` disables the optional update reminder network call. Core render/validation uses Node; browser-based visual checking is optional and is not preinstalled into base-dev by this change.

## Checks and rollout

```sh
bash workspace-images/base-dev/tests/test-agent-tools-init.sh
bash workspace-images/base-dev/tests/test-bailian-install.sh
```

Installer tests mock downloads/platforms and test checksum rejection, not real cross-architecture execution. Native ARM64 Qwen/Bailian version checks and an Archify showcase delivery passed in scratch environments; full base/child image builds, AMD64 execution and authenticated provider calls were not run locally. The agent-tools CI workflow runs native architecture smoke tests without publishing images or using provider secrets.

Merge/build base-dev and inherited images; deploy the updated project-workspace template/runtime module for the new mounts; rebuild/restart workspaces. Restarting an old image alone will not install these CLIs. Existing regular CLI prompt files remain untouched. Node 22 changes the default inherited runtime; project-specific Node pins remain the project's responsibility.

## Upstream references

- https://qwenlm.github.io/qwen-code-docs/en/users/configuration/auth/
- https://github.com/modelstudioai/cli
- https://github.com/likec4/likec4/tree/main/skills/likec4-dsl
- https://github.com/tt-a1i/archify/tree/main/archify
