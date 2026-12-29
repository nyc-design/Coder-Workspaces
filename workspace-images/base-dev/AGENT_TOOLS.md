# Agent tools and diagram skills

## Installed tools

The base image uses Node 22 (approved upgrade from Node 20) and includes:

- Qwen Code `0.27.2` (`qwen`), via the existing npm-global prefix.
- Bailian CLI `2.22.0` (`bl`, also `bailian`), the official `modelstudioai/cli` npm package. Its tarball is checksum-verified; lifecycle hooks are disabled to avoid downloading mutable wiki/skills content into root's home during image build. Registry dependency ranges remain upstream-managed.

- CodexBar CLI `0.86.0` (`codexbar`), checksum-verified static-musl Linux amd64/arm64 release. Its executable, resource bundle and VERSION stay together under `/usr/local/lib/codexbar`.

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
bl auth login --oauth --no-browser --console-site international
bl auth status --output json
bl usage token-plan --console-region ap-southeast-1 --console-site international --output json
```

The pinned Bailian usage command queries Personal/Solo rolling-window usage only; it does not fetch Team credit pools. Team subscriptions need a console-cookie source configured in the host's CodexBar service (or a separately verified future CLI implementation). Do not treat a successful personal response as Team usage.

OAuth login (Bailian 2.16.0 and later) renews the console session by itself, so the AI Usage dashboard no longer loses Alibaba usage when a console cookie expires. With `--no-browser` the CLI prints an authorization link. Open it on any device, sign in to Alibaba Cloud, then copy the whole callback URL from the address bar, even if the page fails to load, and paste it into the terminal. No port forwarding is needed. OAuth does not create or change a model API key, so it does not configure your subscription inference endpoint. We do not run it automatically. Qwen's Token Plan inference key and Bailian's console usage session are separate credentials. Missing auth is reported noninteractively by `bl auth status`; successful status alone does not prove Token Plan usage authorization. Avoid `--verbose` for credential-bearing calls.

### CodexBar CLI and usage dashboard

Usage for Codex, Claude and the Alibaba Token Plan is shown by the host's CodexBar service (`host-services/codexbar/`), linked as the "AI Usage" workspace app. The host and workspace CLI are independently installed; the dashboard is unchanged. The host reads the Alibaba plan through the same shared `bl` login, so the OAuth login command above from any workspace keeps it signed in. Qwen Cloud is a separate provider; do not select it merely because the coding harness is Qwen Code.

For deliberate usage checks from a workspace, use the existing shared Codex/Claude login credentials (no dashboard bearer token required):

```sh
codexbar usage --provider codex --source oauth --json | jq
codexbar usage --provider claude --source oauth --json | jq
```

The image sets `CODEXBAR_CONFIG=/etc/codexbar/config.json`, a copy of the host's `host-services/codexbar/config.json`, so workspace checks use the same provider sources, including the Alibaba `intl-personal` region with `source: cli`. Without that region, the Alibaba check fails with "unsupported Token Plan usage response". Changing the host config rebuilds base-dev. Nothing polls usage automatically at startup. Avoid repeated provider calls, particularly Claude, which can be rate limited. Do not print or log login credentials.

The local `subscription-usage` skill (`skills.d/`) tells agents to map their model to a CodexBar provider by its Coder model prefix, check usage regularly with a `jq` filter, and pace their work to the remaining usage. It explains what the five-hour session, weekly and model-only weekly windows (such as Claude's "Fable only", `usage.extraRateWindows` with id `claude-weekly-scoped-fable`) each mean for the work. Coder does not expose a chat's model to the workspace: the agent token cannot read `/api/v2/chats/{id}`.

## Diagram skills

`skills-install.d/10-base.json` targets only upstream `likec4-dsl` and `archify` directories. Startup installs them using the existing skills CLI into `~/.agents/skills`, then publishes provider links. Upstream skill sources track main, like other existing CLI-managed skills; they are not pinned image snapshots and startup needs network access. Installer failures warn rather than fail workspace startup—check the init log if a skill is absent.

- `likec4-modeling`: our modeling conventions, referring to upstream `likec4-dsl` for syntax and to `implementation-outline` for turning sequence detail views into code.
- `implementation-outline`: our outline-first process for non-trivial functions (step comments in the body, agreed with the user before the code is written). Local skill in `skills.d/`, referenced from the base prompt. Its stage markers (`STUB`, `OUTLINED`, `IMPLEMENTED`, `REVIEWED`) are registered as TodoForge tags in the machine block of `settings.d/10-base.json`; keep the two lists the same. The machine block has one more tag, `CAP` (capability), for task lines in Markdown notes such as `- CAP(Client API, #Sessions: POST /sessions, #Session): Start session`. TodoForge reads the first item as the owner (the consumer) and the `#` items as labels (the endpoint, then the database models), so the tree can be filtered with `@client`, `#Session` or `label:"Sessions: POST /sessions"`. `CAP` is strict, so it only counts when `(` or `:` follows it.
- `archify`: diagrams and one-page explainers as self-contained HTML. Upstream makes explainer pages unasked by default; the base prompt carries upstream's `[archify explainer: on-demand]` rules line, so it is used only when the user invokes it. It does not replace maintained LikeC4 architecture models.
- `excalidraw-library`: how an agent finds, looks at and places items of the shared Excalidraw library with `jq`, and how it adds a library from libraries.excalidraw.com. Local skill in `skills.d/`. The user sees the same library in the editor; see "Excalidraw library" in `docs/image-notes.md`.

## Review skills: Logic Review, V-NOC tours and code review

During outlining, `implementation-outline` attaches a marker-free Markdown checklist to the entry point. Open the note's `.md` file with **Tree Outline: Open Board Preview to the Side** and lock the board group. Tree Outline edits the source checkboxes, so use **File: Save All** before sharing approvals. The board honors `#L` links, unlike V-NOC's document viewer. The agent refreshes those links when definitions move.

The base machine setting `markdown.preview.frontMatter` hides metadata in all Markdown previews in both editors. Set it to `table` in workspace settings to show it again. Keep the note after implementation so a requested tour can compare code with approved logic.

V-NOC (`vnoc.vnoc`, built in `extensions/vnoc.vnoc/`) replaces the Agent Walkthrough, ShowMe, Code Walkthrough and Codescape extensions and the old `walkthrough`, `showme` and `highlight` skills. Upstream's `vnoc` (notes) and `vnoc-tour` (tours) skills are installed from `skills-install.d/10-base.json`, so they change as V-NOC does. Two local wrapper skills say only what differs from `vnoc-tour`:

- `vnoc-tour-review`: the agent builds the tour in its own workspace and worktree, shares it to `.vnoc/tours/`, commits and pushes it, and names the branch for the user to pull and play. It also says how to keep a shared tour current and in reading order by editing it (`--replace` for one stop, `export` and `import --replace` for order and nesting).
- `vnoc-tour-live`: the user attached their own workspace. The agent runs `vnoc` in the folder the editor has open (the main checkout), follows the reader with `vnoc tour where` and `vnoc tour go`, and keeps the tour private unless asked.

The image installs the `vnoc` command in `/usr/local/bin`, with its `vnoc-driver-*` programs beside it, so agents can call plain `vnoc` as the skills say. The Dockerfile takes `vnoc-cli-<target>.tar.gz` from this repo's newest `vnoc.vnoc` release, which `extensions/vnoc.vnoc/build.sh` publishes beside the VSIX. Upstream's `install.sh` is not used because it has no `linux-arm64` build and expects upstream's release layout. The command is as new as the image, and the extension is as new as the last workspace start, so the two can differ by a release until the weekly image rebuild.

The base prompt picks between them with `CODER_WORKSPACE_MODE` (`self` or `agent`), which `project-workspace` sets from its `workspace_mode` parameter. The base prompt owns note consultation, automatic initialization and marker policy because an agent can load an upstream skill without reading a wrapper. Reading code never creates a store. Adding a note, a Logic Review or a tour initializes a missing store.

Documentation about one folder, file, class or function belongs in V-NOC notes, not in `docs/`. Documentation about the whole repository or service belongs in `docs/`, repository rules in `AGENTS.md`, architecture in LikeC4, and tasks on the Backlog.md board. V-NOC is not the home for everything, because version 0.5.1 cannot attach a note to the repository root, a constant, or a Rust or YAML file. The reasons are kept here and not in the prompt, because the prompt is sent on every turn and each added word costs usage. Three of its rules need explaining:

- Agents read the notes on the class, file and parent folders too, because `vnoc doc read` on a method returns only that method's notes.
- Agents run `vnoc check` after a rename, because without source ID markers a rename detaches the note. Renaming a folder detaches every note inside it, and `vnoc relink` reattaches one note at a time. The prompt does not mention `vnoc relink`, because `vnoc check` prints that command for each detached note.
- Agents add notes without asking, and create the store if it is missing. This overrides the upstream `vnoc` skill, which tells agents to offer a note and wait.

- `backlog-md`: several Coder agents share one [Backlog.md](https://github.com/MrLesk/Backlog.md) board in two modes. Either the user leads and starts one agent chat per task, or a lead agent takes tasks itself and hands others to subagents. The board lives on an orphan `backlog` branch, checked out at `/workspaces/worktrees/backlog/<Repo>` with `autoCommit` on, so code branches never carry task files. Base-dev installs the `backlog` CLI and the `ysamlan.vscode-backlog-md` board extension. The Backlog.md 1.57 CLI reads tasks only from its own checkout, even when another worktree has committed a change, so every agent runs `backlog` with `BACKLOG_CWD` set to the board worktree, and each task has one writer at a time, because parallel edits to one task can lose an update. The image installs `backlog` from this repository's `backlog.md` release (`extensions/backlog.md/`), not from npm. Its patch lets `backlog browser` answer through the workspace's Coder link, which upstream's server refuses because it trusts only loopback host names. The skill defers task writing and closing to the guides that `backlog instructions` prints. It is local because upstream has not published a skill yet, and the community skills we found predate those guides and do not cover subagents.
- `code-review`: a fresh agent reviews another agent's PR, commit or range read-only, verifies the author's claims, asks whether the overall approach is the simplest and most DRY way to the goal, runs the tests and reports findings by severity with `path:line` evidence. It posts to GitHub only when asked, and never approves. It is local because the upstream review skills we looked at (`mattpocock/skills`, Gemini CLI's `code-reviewer`, `SpillwaveSolutions/pr-reviewer-skill`) do not check our conventions: maintained libraries over hand-written code, `AGENTS.md`, V-NOC notes and outline comments.

Coder Agents discovers the canonical catalog through the existing `CODER_AGENT_EXP_SKILLS_DIRS` template environment. Skills become available after workspace attachment/startup, not in workspace-less central chats. Skills that must work without a workspace (workspace creation, Mac development) are organization skills in `coder-agents-config/skills/`; see "Skill levels" in that directory's README. Full skill bodies are loaded on demand rather than copied into the central system prompt. `ARCHIFY_UPDATE_CHECK_DISABLED=1` disables the optional update reminder network call. Core render/validation uses Node; browser-based visual checking is optional and is not preinstalled into base-dev by this change.

## Checks and rollout

```sh
bash workspace-images/base-dev/tests/test-agent-tools-init.sh
bash workspace-images/base-dev/tests/test-bailian-install.sh
bash workspace-images/base-dev/tests/test-codexbar-install.sh
```

Installer tests mock downloads/platforms and test checksum rejection, not real cross-architecture execution. Native ARM64 Qwen/Bailian version checks and an Archify showcase delivery passed in scratch environments; full base/child image builds, AMD64 execution and authenticated provider calls were not run locally. The agent-tools CI workflow runs native architecture smoke tests without publishing images or using provider secrets.

Merge/build base-dev and inherited images; deploy the updated project-workspace template/runtime module for the new mounts; rebuild/restart workspaces. Restarting an old image alone will not install these CLIs. Existing regular CLI prompt files remain untouched. Node 22 changes the default inherited runtime; project-specific Node pins remain the project's responsibility.

## Upstream references

- https://qwenlm.github.io/qwen-code-docs/en/users/configuration/auth/
- https://github.com/modelstudioai/cli
- https://github.com/steipete/CodexBar/blob/v0.86.0/docs/configuration.md
- https://github.com/steipete/CodexBar/blob/v0.86.0/docs/alibaba-token-plan.md
- https://github.com/likec4/likec4/tree/main/skills/likec4-dsl
- https://github.com/tt-a1i/archify/tree/main/archify
