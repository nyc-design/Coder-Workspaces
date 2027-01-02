# Agent tooling: prompts, skills, MCP servers and central config

## MCP Server Lifecycle Management
Stdio-based MCP servers (likec4, stitch, playwright, pen.dev) can become orphans when a Claude/HAPI session restarts or crashes. Two mechanisms prevent accumulation:

1. **`mcp-wrap`** (`/usr/local/bin/mcp-wrap`) — Python wrapper that sets `PR_SET_PDEATHSIG(SIGTERM)` before `exec`'ing the real MCP server. The kernel automatically sends SIGTERM when the parent agent process dies. All stdio MCP commands in `mcp.tf` are wrapped: `command = "mcp-wrap"`, `args = ["original-cmd", ...]`. This is the primary defense.

2. **`mcp-cleanup`** (`/usr/local/bin/mcp-cleanup`) — Bash script that finds and kills MCP processes whose PPID is 1 (reparented to init = orphaned). Runs as a background watcher every 5 minutes via `09-mcp-cleanup.sh` init script, and once during workspace shutdown. This is the safety net for edge cases (grandchild processes, npx wrappers).

- HTTP-type MCP servers (context7, grep) are remote and unaffected
- VS Code extension MCP configs (Gemini) are not wrapped — VS Code manages those lifecycles
- The Coder MCP server is managed by the Coder agent itself

## RTK (Reducer ToolKit) — LLM Context Optimization
RTK automatically optimizes command output to reduce token costs across all AI agents.

**How it works:**
- **Claude Code** — PreToolUse hooks transparently rewrite Bash commands before execution
- **Codex/Gemini** — Shell aliases automatically wrap common commands (git, ls, docker, kubectl, npm, pip, etc.)
- **Intelligent summarization** — Recognizes and optimizes output from 20+ common CLI tools
- **Token savings tracking** — Run `rtk gain` to see cumulative token reduction across all agents

**Dual initialization strategy:**
1. **Claude Code hooks** — Uses RTK's built-in `rtk init -g --auto-patch` for PreToolUse integration
   - RTK handles settings backup, hook script creation, and JSON patching
   - Requires Claude Code restart after first init to activate

2. **Shell aliases** — Auto-configured in `~/.rtk_aliases`, loaded via `BASH_ENV`
   - Active ONLY in non-interactive shells (AI agent command execution)
   - Covers: git, gh, ls, tree, find, grep, rg, docker, kubectl, npm, pip
   - Loaded via `BASH_ENV` — bash sources this file for every non-interactive shell
   - `.profile` and `.bashrc` export `BASH_ENV=$HOME/.rtk_aliases`
   - Alias file guards with `[[ $- != *i* ]]` to disable in interactive terminals

**Key files:**
- `~/.claude/hooks/rtk-rewrite.sh` — PreToolUse hook script (created by rtk init)
- `~/.claude/settings.json` — Hook registration (backed up to .bak by rtk init)
- `~/.rtk_aliases` — Shell alias definitions for Codex/Gemini
- `~/.profile` / `~/.bashrc` — Export `BASH_ENV` pointing to aliases file
- `~/.claude/RTK.md` — Minimal reference documentation (reduces inline token cost)

**Manual usage:**
```bash
rtk git log --oneline -20  # Explicitly wrap any command
rtk gain                    # Check token savings
```

**Installation:**
- Binary installed to `/usr/local/bin/rtk` during Docker build (multi-arch support)
- Dual configuration runs automatically via `05-rtk.sh` on workspace startup
- Claude Code: restart required after first init
- Codex/Gemini: active immediately in new shell sessions

## Agent System Prompts (per-workspace)

System prompts are assembled from per-image text fragments and wired into every
agent's expected read path so Coder Agents (chatd) and in-workspace CLIs
(Claude Code, Codex, Gemini) all see the same content.

- `workspace-images/base-dev/system_prompt.txt` is copied into the image at
  `/usr/local/share/workspace-prompts/00-base.txt` (universal content).
- Each child image (`vite-dev`, `fullstack-dev`, `playwright-dev`, etc.) can
  contribute a `system_prompt_extension.txt` that's copied to
  `/usr/local/share/workspace-prompts/20-<image>.txt`. fullstack-dev adds its
  own at `30-fullstack.txt` so it stacks on top of the inherited vite prompt.
- [`11-agent-prompts.sh`](../workspace-images/base-dev/init.d/11-agent-prompts.sh)
  concatenates `*.txt` in sorted order into `~/.coder/AGENTS.md` (the path
  Coder Agents reads by default — see chatd's `agent/agentcontextconfig/api.go`
  `DefaultInstructionsFile`). It then symlinks `~/.claude/CLAUDE.md`,
  `~/.codex/AGENTS.md`, and `~/.gemini/GEMINI.md` to that canonical file so
  there's a single source of truth with zero content duplication.
- Layered workspace contributions are standardized across image folders.
  Every image folder (base-dev included) has `init.d/`, `extensions.d/`,
  `settings.d/`, `skills.d/`, `skills-install.d/`, `just.d/`, `mcp.d/` and a
  system prompt (`system_prompt_extension.txt`; base-dev's is `system_prompt.txt`),
  installed by one
  `RUN --mount=type=bind` call to `base-dev/scripts/install-workspace-layer`
  so each folder adds a single image layer. Each call also rebuilds
  `/usr/local/share/workspace-mcp/mcp.json` from every `mcp.d/*.json`
  (`{"mcpServers": {...}}`) installed so far; a later image wins on a server
  name, and `mcp.d/<server>/` subfolders hold files a server reads. Test:
  `base-dev/tests/test-install-workspace-layer.sh`. Keep images under about 60 layers
  (`docker buildx imagetools inspect --raw`): sysbox cannot start an image
  with about 70 or more on the host's overlay2 store (`setting up ID-mapped
  mount on path l/...`, nestybox/sysbox#725). Future
  image-specific contributions can be dropped into those paths without
  editing the Dockerfile first; Docker layer inheritance stacks base →
  language/framework → fullstack by copying into the same `/usr/local/share/workspace-*`
  destinations.
- An image folder can also have a `guide.md`, a few lines that tell the user, not
  agents, how to do something in the workspace. `install-workspace-layer` copies it
  to `/usr/local/share/workspace-guide.d/`, and `16-workspace-guide.sh` joins the
  files, base first, into `~/WORKSPACE-GUIDE.md` on every start. `just -g guide`
  opens it, and `workbench.editorAssociations` shows it as a rendered preview. Keep
  each entry to one line, because the user wants a quick reminder, not documentation.
- Skill catalogs are unified under one canonical at `~/.agents/skills`. The
  folder is in each workspace's persistent home volume, so every start updates it with
  `workspace-images/base-dev/init.d/13-agent-skills.sh` from two image-layer
  inputs: `/usr/local/share/workspace-skills.d/` (per-skill SKILL.md
  directories) and `/usr/local/share/workspace-skills-install.d/` (JSON
  arrays of `skills` CLI package names). Child images contribute by putting
  files under their placeholder `skills.d/` and `skills-install.d/` paths; the
  pre-wired Dockerfile COPYs stack those into the shared runtime dirs. After
  building the canonical, the init script publishes **per-skill** symlinks
  into each agent's expected skills dir (`~/.claude/skills/<name>`,
  `~/.codex/skills/<name>`, `~/.gemini/skills/<name>`, `~/.coder/skills/<name>`).
  Provider dirs are still bind-mounted from the host, so stale per-skill
  symlinks are cleaned each run before the canonical is republished.
  A skill the image ships is replaced, and removed once the image no longer ships
  it. `just -g update-skills` does the same with the skills on `main`, for the
  image folders listed in `/usr/local/share/workspace-image-folders`.
  Coder Agents (chatd)
  doesn't auto-discover `~/.agents/skills` — its built-in `SkillsDir`
  default is `.agents/skills` resolved relative to the project dir. The
  `coder_agent` env in `workspace-templates/project-workspace/main.tf`
  sets `CODER_AGENT_EXP_SKILLS_DIRS=~/.agents/skills,.agents/skills` so
  chatd reads both user-level and project-local catalogs. All follow the
  [agentskills.io](https://agentskills.io) `SKILL.md` format.
- First-run migration in `11-agent-prompts.sh` converts each per-agent
  skills/ real directory into a folder-level symlink: skills with
  `SKILL.md` not already in the canonical are adopted; everything else
  (loose `.md` files, duplicate skill dirs, agent-specific subfolders like
  Codex's `.system/`) is moved under `~/.agents/skills-migration-backup/`
  for manual reconciliation. Per-skill symlinks (CLI-managed) are simply
  removed since the targets already live in the canonical.
- Existing user-edited regular files outside the skills dirs (e.g.,
  `~/.claude/CLAUDE.md`) are NOT overwritten — the symlink helper only
  replaces broken/missing links.

## Coder Agents Central Config

Git-tracked admin config for Coder Agents (chatd) lives in
`coder-agents-config/`. The `update-coder-agents-config.yaml` workflow runs
`coder-agents-config/sync.sh` on every commit that touches that directory and
applies these resources idempotently:

| File | Synced to | Stable identity |
|---|---|---|
| `providers.yaml` | `/api/v2/ai/providers` | `name` |
| `models.yaml` | `/api/v2/organizations/{org}/chats/models` | `(provider, model)` |
| `mcp-servers.yaml` | `/api/v2/organizations/{org}/mcp-servers` | `slug` |
| `skills/`, `skills-install.json` | `/api/experimental/organizations/{org}/skills` | frontmatter `name` |
| `deployment-system-prompt.txt` | `/api/v2/chats/config/system-prompt` | (singleton) |
| `organization-system-prompt.txt` | `/api/v2/organizations/{org}/chats/config/system-prompt` | (per organization) |

`${VAR}` placeholders in YAML are substituted from the workflow's env at sync
time — secrets live in GitHub Actions secrets (`CODER_URL`,
`CODER_SESSION_TOKEN`, `LLM_GATEWAY_API_KEY`, `CONTEXT7_API_KEY`,
`GH_PAT_FOR_MCP`).

Sync is **additive** — items only present in Coder admin (manually added
in the UI) are not removed. To remove an item, delete it manually. See
`coder-agents-config/README.md` for full semantics + caveats.

Skills exist at four levels: Coder Agents central (`coder-agents-config/skills/`,
available with or without a workspace), base workspace image, runtime-specific
image (both via `skills.d/` + `skills-install.d/`), and repo (`.agents/skills/`).
The `workspace-creation`, `coder-subagents`, `mac-development`, `windows-development`, `local-delegation`, `chat-handoff` and `short-replies` skills are central. `short-replies` limits the final reply of each turn to key points and questions when the user asks for that. `chat-handoff` saves what a long chat learned to the repository and project memory, then writes a prompt for `/compact` or a new chat. Use `local-delegation` to run and resume Claude Code or Codex CLI sessions through Desktop Commander on either machine. Coder Agents uses Coder's built-in project memory; the old agentmemory skills are in `coder-agents-config/archived-skills/` (the host still runs agentmemory for other clients).
See "Skill levels" in `coder-agents-config/README.md`.

The central prompts are intentionally minimal and split by scope, like the
resources they refer to: `deployment-system-prompt.txt` (deployment) holds only general
behaviour, `organization-system-prompt.txt` holds the pointers to those skills,
the project memory note and the chat handoff note. They stack on top of (a) Coder's built-in default prompt and (b) the
per-workspace `~/.coder/AGENTS.md` injected by the workspace agent.

**OpenAI sidecar base URL gotcha:** Coder's OpenAI provider path handling comes
from `fantasy/providers/openai`, which treats a custom base URL as the full API
root and appends `/responses` directly. OmniRoute answers on
`llm.tapiavala.com`, so the public provider base URLs are
`https://llm.tapiavala.com` for Anthropic/Google and `https://llm.tapiavala.com/v1`
for OpenAI (the `/v1` is required because Coder's OpenAI provider appends
`/responses` directly to the configured base).

Requests are not compressed on the way. The Headroom compression proxy and its
retrieval MCP tool were removed on 2026-12-25; "No compression layer" in
[host-services/README.md](../host-services/README.md) gives the measurement.

## Base agent tools and diagram skills

Base-dev now uses Node 22 and includes Qwen Code, Bailian (`bl`) and CodexBar CLI (`codexbar`).
Qwen/Bailian state is host-shared via `.qwen`/`.bailian` runtime mounts; credentials
are user-provisioned, never baked in. Qwen receives the canonical prompt and skills.
The base skill manifest adds upstream LikeC4 DSL and Archify (explanatory HTML,
not a replacement for maintained LikeC4 models; on demand only, via the
`[archify explainer: on-demand]` line in the base prompt). V-NOC tours
(`vnoc-tour-review`, `vnoc-tour-live`) cover
reviewing an agent's work in the editor; the local `code-review` skill has a
fresh agent review another agent's PR or commit read-only. Every agent that
changes code works in its own worktree at `/workspaces/worktrees/<branch>/<repo>`
(slashes in the branch become dashes), so
several agents can share one workspace (base prompt line + `git-worktrees` skill).
The machine setting `betterWorktrees.worktreePathTemplate` in
`settings.d/10-base.json` makes the Better Worktrees extension use the same
path, which Scopes Manager needs. See
`workspace-images/base-dev/AGENT_TOOLS.md` for international Token Plan login,
host-directory prerequisites, validation and rollout.
`host-services/codexbar/` runs `codexbar serve` on the host VM against the same
read-only credential dirs; `usage.tapiavala.com` is the "AI Usage" workspace app
(`workspace-apps` `ai_usage_url`), replacing the per-vendor usage links.
The in-workspace `codexbar` CLI is available for deliberate usage checks using existing credentials, with the host's provider config (`CODEXBAR_CONFIG`); the `subscription-usage` skill tells agents when and how to check. The host service is installed independently.

The fullstack-dev image adds the skills of the full-stack design workflow (`workspace-images/fullstack-dev/skills.d/`), and its prompt extension points to the first of them. `fullstack-workflow` gives the order of the steps and how to find the step a project is at. `service-scaffold` writes the service list and scaffolds the services folder. `user-flow-diagrams` draws one Mermaid sequence diagram per major user flow. `capability-map` works from the web app down to the internal services and back, and the user checks each step before the next. It lists what the app needs from the Client API as TodoForge `CAP` lines, groups those into pages, modals and navigation, and has the agent draw wireframes from the shared Excalidraw library (base `excalidraw-library` skill). `cap_callouts.py` fills the wireframes' callouts from those lines and checks that every line is drawn. The skill then lists what the internal services must provide, groups their lines into routes and endpoints, works back to the Client API's endpoints and the internal endpoints each one calls (`check_capabilities.py` checks both), shows those on the wireframes, and last maps the third-party APIs and runtime dependencies of each endpoint as `DEP` lines. The base `likec4-modeling` skill then sets up the LikeC4 model from the capability notes, and keeps it in step with the repository afterwards. `endpoint-scaffold` writes empty database models and contracts and one typed stub per endpoint, for all services in one pass. `endpoint-backlog` adds the Backlog.md tasks on top of the base `backlog-md` skill: one per endpoint, and per service one for filling in the database models and one for the contracts. One agent per service then works through that service's tasks, as the same skill describes: it fills those in, called services first, and the base `implementation-outline` skill takes each endpoint to finished code.

Repo instruction files: `AGENTS.md` is canonical (short, links to detailed docs);
the base prompt tells agents never to create a separate `CLAUDE.md`. In this repo
`CLAUDE.md` is a symlink to `AGENTS.md`, and the detail lives in `docs/`.
