# Coder Workspace Images Repository

This repository contains Docker build files and initialization scripts for Coder workspace images. It provides standardized development environments with pre-configured tooling and automated setup scripts.

## Repository Structure

```
.github/workflows/         # GitHub Actions for automated Docker builds
├── build-base-dev.yaml   # Multi-arch build for base development image
├── build-extensions.yaml # Builds extensions/<id> into GitHub releases
├── build-cpp-dev.yaml    # C++ development image build
├── build-fullstack-dev.yaml  # Full-stack development image build
├── build-vite-dev.yaml   # Vite/React development image build
├── build-python-dev.yaml # Python development image build
├── build-rust-dev.yaml   # Rust development image build
└── build-swift-dev.yaml  # Swift development image build

extensions/                # Patched / in-house editor extensions, built into GitHub releases (extensions/README.md)

workspace-images/          # Docker images for different development stacks
├── base-dev/             # Foundation image with core tools (Docker, GCP CLI, Node.js, AI CLIs, RTK)
│   └── init.d/           # Modular init scripts (01-docker, 02-starship, ..., 05-rtk, ..., 10-mcp-cleanup)
├── python-shared/        # Shared Python contributions (init.d, settings.d, extensions.d, skills.d) layered into python-dev and fullstack-dev
│   └── scripts/install-python.sh # Python tools + libs install script (build-time, used by both Dockerfiles)
├── cpp-dev/              # C++ development environment (gcc/clang/cmake/ninja/vcpkg)
├── fullstack-dev/        # Full-stack web development (extends vite-dev + shared Python)
├── vite-dev/             # Vite/React specific setup (Node.js, Playwright, npm globals)
├── playwright-dev/       # Browser testing with VNC support
├── python-dev/           # Python development environment (uses python-shared/scripts/install-python.sh)
├── modeling-dev/         # Python-based modeling environment with Blender (extends python-dev)
├── rust-dev/             # Rust development environment (rustup, cargo, clippy, rustfmt)
└── swift-dev/            # Swift development environment (swift.org Linux toolchain, SwiftLint)

workspace-templates/       # Coder workspace template definitions
├── windows-server-gcp/    # Windows VM on GCP with browser-based RDP access
├── vm-ssh-gateway/        # Workspace code-server with an existing VM opened as an ssh:// folder (SSH FS); terminals and agents reach the VM over SSH, nothing installed on it
└── project-workspace/     # Default GitHub-repo / new-project workspace (self mode + agent mode)

workspace-modules/         # Reusable Terraform modules for workspace templates
├── workspace-apps/        # coder_app metadata
├── workspace-devcontainer/ # devcontainer.json image, clone, env, lifecycle commands (replaces envbuilder)
├── workspace-envbuilder/  # legacy; only read by template versions still on envbuilder
├── workspace-runtime/     # runtime container/env wiring
├── workspace-secrets/     # GCP Secret Manager fetches
└── workspace-startup/     # startup script aggregation

host-services/             # docker-compose snippets that run on the host VM
├── coder-pwa/             # Traefik-fronted PWA installer page
├── agentmemory/           # Persistent memory backend (built image, GHCR)
├── cliproxy/              # Claude Code + Codex + Gemini OAuth proxy (built image, GHCR)
├── codexbar/              # CodexBar `serve` usage dashboard for Codex/Claude/Alibaba (built image, GHCR)
├── headroom/              # Upstream compression proxy + authenticated HTTP retrieval MCP (built image, GHCR)
├── meridian/              # Claude Pro/Max subscription proxy (compose-only)
└── omniroute/             # Multi-provider AI gateway incl. Kiro (compose-only)

coder-agents-config/       # git-tracked admin config for Coder Agents (chatd)
├── providers.yaml         # chat providers (anthropic / openai / google)
├── models.yaml            # chat model configs (provider + model + ctx limit)
├── mcp-servers.yaml       # MCP servers (context7 / grep / github)
├── skills/                # organization skills (one SKILL.md per directory)
├── skills-install.json    # upstream skills to sync as organization skills
├── deployment-system-prompt.txt      # deployment-wide system prompt
├── organization-system-prompt.txt  # organization system prompt (MCP/skill pointers)
└── sync.sh                # called by update-coder-agents-config.yaml workflow
```

## Key Architecture Concepts

### Docker Image Hierarchy
```
base-dev (core tools, Docker, Git, GCP, AI CLIs)
├── python-dev (uses python-shared/scripts/install-python.sh)
│   └── modeling-dev (Python + Blender)
├── vite-dev (Node.js, npm globals, Playwright)
│   └── fullstack-dev (uses python-shared/scripts/install-python.sh + fastapi/uvicorn)
├── cpp-dev
├── rust-dev (rustup stable + clippy + rustfmt + cargo-binstall)
├── swift-dev (swift.org Linux toolchain + SwiftLint + asc; no Apple SDKs)
└── playwright-dev
```

### Initialization System
- Modular init scripts in `workspace-images/base-dev/init.d/` are COPY'd to `/usr/local/share/workspace-init.d/`
- `run-workspace-inits` runner iterates `workspace-init.d/*.sh` in sorted order
- Numbering convention: `01-12` base-dev core, `20-29` language-specific, `30-39` composite
- Language-specific scripts placed in `/usr/local/share/workspace-init.d/` by child Dockerfiles
- Auto-executed by Coder agent on workspace startup

#### Base-dev Init Scripts (01-11)
| Script | Purpose |
|--------|---------|
| `01-docker.sh` | Docker daemon startup, socket permissions |
| `02-starship.sh` | Starship prompt + Lion theme |
| `03-git.sh` | GitHub auth, git pull defaults, global gitignore |
| `04-gcp.sh` | Points gcloud at the default `coder-nt` project; project secrets are loaded on demand with `just -g refresh-secrets` |
| `05-rtk.sh` | RTK context optimizer hook configuration for all AI agents |
| `06-code-server.sh` | code-server GitHub auth extension/product metadata patches |
| `09-shell-helpers.sh` | Removes the old helper functions (now `just -g` recipes) from `~/.bashrc` |
| `10-mcp-cleanup.sh` | Periodic orphaned MCP process reaper (safety net) |
| `11-agent-prompts.sh` | Assemble per-image system prompt → write to `~/.coder/AGENTS.md`; symlink `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`, `~/.gemini/GEMINI.md` to it; symlink `~/.coder/skills` to `~/.claude/skills` |
| `13-agent-skills.sh` | Rebuild `~/.agents/skills` from image skills and publish them to each agent |
| `14-global-justfile.sh` | Write `~/.config/just/justfile` (`just -g`) importing every image's `just.d/*.just` |
| `28-project-customizations.sh` | Layer project devcontainer settings and install project extension recommendations |

### MCP Server Lifecycle Management
Stdio-based MCP servers (likec4, stitch, playwright, pen.dev) can become orphans when a Claude/HAPI session restarts or crashes. Two mechanisms prevent accumulation:

1. **`mcp-wrap`** (`/usr/local/bin/mcp-wrap`) — Python wrapper that sets `PR_SET_PDEATHSIG(SIGTERM)` before `exec`'ing the real MCP server. The kernel automatically sends SIGTERM when the parent agent process dies. All stdio MCP commands in `mcp.tf` are wrapped: `command = "mcp-wrap"`, `args = ["original-cmd", ...]`. This is the primary defense.

2. **`mcp-cleanup`** (`/usr/local/bin/mcp-cleanup`) — Bash script that finds and kills MCP processes whose PPID is 1 (reparented to init = orphaned). Runs as a background watcher every 5 minutes via `09-mcp-cleanup.sh` init script, and once during workspace shutdown. This is the safety net for edge cases (grandchild processes, npx wrappers).

- HTTP-type MCP servers (context7, grep) are remote and unaffected
- VS Code extension MCP configs (Gemini) are not wrapped — VS Code manages those lifecycles
- The Coder MCP server is managed by the Coder agent itself

### RTK (Reducer ToolKit) — LLM Context Optimization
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

### Agent System Prompts (per-workspace)

System prompts are assembled from per-image text fragments and wired into every
agent's expected read path so Coder Agents (chatd) and in-workspace CLIs
(Claude Code, Codex, Gemini) all see the same content.

- `workspace-images/base-dev/system_prompt.txt` is copied into the image at
  `/usr/local/share/workspace-prompts/00-base.txt` (universal content).
- Each child image (`vite-dev`, `fullstack-dev`, `playwright-dev`, etc.) can
  contribute a `system_prompt_extension.txt` that's copied to
  `/usr/local/share/workspace-prompts/20-<image>.txt`. fullstack-dev adds its
  own at `30-fullstack.txt` so it stacks on top of the inherited vite prompt.
- [`11-agent-prompts.sh`](workspace-images/base-dev/init.d/11-agent-prompts.sh)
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
- Skill catalogs are unified under one canonical at `~/.agents/skills`. The
  canonical is **ephemeral per workspace** — rebuilt on every start by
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

### Coder Agents Central Config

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
The `workspace-creation` and `mac-development` skills are central. Coder Agents uses Coder's built-in project memory; the old agentmemory skills are in `coder-agents-config/archived-skills/` (the host still runs agentmemory for other clients).
See "Skill levels" in `coder-agents-config/README.md`.

The central prompts are intentionally minimal and split by scope, like the
resources they refer to: `deployment-system-prompt.txt` (deployment) holds only general
behaviour, `organization-system-prompt.txt` holds the pointers to those skills,
the project memory note and the Headroom retrieval note. They stack on top of (a) Coder's built-in default prompt and (b) the
per-workspace `~/.coder/AGENTS.md` injected by the workspace agent.

**OpenAI sidecar base URL gotcha:** Coder's OpenAI provider path handling comes
from `fantasy/providers/openai`, which treats a custom base URL as the full API
root and appends `/responses` directly. Headroom is root-mounted on
`llm.tapiavala.com`, so the public provider base URLs are
`https://llm.tapiavala.com` for Anthropic/Google and `https://llm.tapiavala.com/v1`
for OpenAI (the `/v1` is required because Coder's OpenAI provider appends
`/responses` directly to the configured base).

### Headroom retrieval for native Coder Agents

`host-services/headroom/docker-compose.snippet.yml` runs one derived image,
`ghcr.io/nyc-design/headroom:latest`, matching agentmemory's packaging pattern.
It extends upstream Headroom without forking or patching its code. A Python
entrypoint supervises the proxy and extracted FastMCP HTTP retrieval adapter;
either child exiting stops the container, shutdown signals stop both process
groups, and the healthcheck probes both listeners.

Central MCP uses `https://llm.tapiavala.com/mcp`, slug `headroom`, and
`availability: force_on`; chatd exposes `headroom__headroom_retrieve`. The adapter
retrieves through `http://127.0.0.1:8787/v1/retrieve`, sharing the proxy CCR store.
MCP requires `HEADROOM_MCP_SECRET` bearer authentication, with fail-closed startup
and constant-time comparison. Central config fetches that secret from GCP.
Explicit-priority Traefik routing sends `/mcp` to 8788, uses a model API allowlist (including `/p/<name>` aliases) on 8787, and
sends all unmatched public paths to a 404 deny backend. Public dashboard and
operational endpoints are intentionally unavailable; LLM authentication is unchanged. Localhost REST retrieval and internal healthchecks still work.
All external clients share trusted retrieval access; provision the secret before
deploying, as documented in the Headroom README.
Native delegation and retrieval results are excluded from compression, document
compaction is disabled, and synthetic retrieval injection is disabled.

`build-headroom.yaml` runs native AMD64/ARM64 regression and lifecycle tests.
PRs and feature-branch manual dispatches do not publish. Main-branch runs publish
GHCR images; weekly rebuilds pull upstream updates and pin publication to the
tested base digest. See `host-services/headroom/README.md` for migration steps,
cache persistence, test commands, and deployment validation limits.

### Modeling Image Integration

`modeling-dev` extends `python-dev`. Existing repositories select it through
`.devcontainer/devcontainer.json`; the template runs whatever image that file names.
No modeling new-project scaffold exists (`nyc-design/Project-Scaffolds` has no
`scaffold/modeling` branch), so `new_project_type=modeling` is not offered.

ARM64 Blender uses the user-approved community package from
[`lfdevs/blender-linux-arm64`](https://github.com/lfdevs/blender-linux-arm64),
stable release `v5.1.0`, asset
`blender-5.1.0-git20260325.ae6d847d66fa-aarch64.tar.gz`, SHA-256
`a4927219950566af13572e72f31b5bcb8baf87190ee86a26e2572ce7fd059793`.
This is not an official Blender Foundation ARM64 Linux binary. Updates require
explicit review; no source compilation or automatic updates are configured.
The obsolete source-build workflow and `blender-build/` tooling remain removed.

Native package checks pass for background version `5.1.0`, USD support (`true`),
default-scene USDZ export and archive integrity, and CPU rendering with denoising
disabled. Denoising enabled fails with `SIGILL`. Apple Vision Pro / RealityKit
device compatibility and the full modeling image build remain untested.
See [MODELING_WORKSPACE.md](MODELING_WORKSPACE.md) for validation limits and integration prerequisites.

### Workspace container (project-workspace)

`project-workspace` runs the project's devcontainer image directly; envbuilder is
no longer involved. `workspace-modules/workspace-devcontainer` reads only the
`image` from `.devcontainer/devcontainer.json` on GitHub at plan time (default
branch, or the `scaffold/<type>` branch for new projects), falling back to
`base-dev`. The container entrypoint then fixes ownership as root, clones the
repo if the project folder is empty, exports `containerEnv`/`remoteEnv` from the
checked-out file (`scripts/devcontainer.sh`, needs `python3` in the image), and
only then starts the agent, so the repo exists before the agent connects (the
order envbuilder had). The agent's `startup_script` comes from the module:
lifecycle commands from the checked-out file, then the init pipeline. A failed
clone or an unreadable file is logged and does not stop the workspace.

The image runs by digest: each start resolves the tag (`:latest`) against the
registry and pulls `<repo>@<digest>` if the host does not have it. Pulling by
tag is not enough, because the Docker provider only pulls when no local image
has that name. `scripts/prune-images.sh` (a `local-exec` on the provisioner,
which shares the host's Docker socket) then removes the other versions of that
repository; Docker keeps any that a running workspace still uses.
`vm-ssh-gateway` uses the same module for its `base-dev` image only (empty
`repo`), so it gets the same pull and prune.

Only prebuilt images are supported (no Dockerfile builds or devcontainer
features). Details, the supported `devcontainer.json` settings and failure
behaviour: [`workspace-templates/project-workspace/README.md`](workspace-templates/project-workspace/README.md).

Shared modules are fetched from `main` on every workspace build, including by
workspaces still on an older template version. Change them compatibly, and do
not remove `workspace-envbuilder` or rename `workspace-runtime` inputs until no
workspace is on an envbuilder template version.

### Shared Install Scripts
- `workspace-images/python-shared/scripts/install-python.sh` — Python apt + pip packages used by both python-dev and fullstack-dev (build-time, root install)
- Eliminates duplication: both images COPY and RUN the same script

### Shared extension cache lifecycle

All workspaces on a VM share one extension cache: `~/.vscode-extensions/shared`
and `~/.vscode-extensions/vscode-web` are host bind mounts
(`workspace-modules/workspace-runtime/main.tf`). Each editor's own extensions
dir (`~/.vscode-extensions/code-server`, `~/.vscode-extensions/vscode-web-editor`,
`~/.vscode-server/extensions`, `~/.cursor-server/extensions`) is per-workspace
and contains only symlinks into the shared cache. VS Code Web's dir also links
the Marketplace-only extensions from the `vscode-web` store; it used to run on
that host-shared store directly, where every workspace rewrote the same
symlinks and `extensions.json`, and `vscode-web-launch.sh` still falls back to
the store on images without the per-workspace dir. Three init scripts manage
the lifecycle:

| Script | Role |
|---|---|
| `25-extensions-install.sh` | Install manifest ids into the shared cache if the wanted version is absent. Never uninstalls. For unpinned OpenVSX ids the wanted version is the newest stable release whose `engines.vscode` code-server satisfies. Ids under the manifest key `github` come from GitHub releases instead (see "Extensions from GitHub releases" below). Each install runs under a per-cache `flock` (`<cache>/.install.lock`), so workspaces starting together install a new version once instead of racing on it. |
| `30-extensions-activate.sh` | Promote UI-installed real dirs into the cache; symlink exactly one active version per id into each editor dir (the pin, else the highest version that editor's VS Code version can run per `engines.vscode`, so editors on different VS Code versions can activate different versions of one id; a `github` id is pinned to the release build that `25-extensions-install.sh` installed); reconcile each per-workspace editor's `extensions.json` / `.obsolete` with those symlinks (the editors trust that registry and do not rescan, so a repointed id otherwise shows as an invalid extension); write this workspace's **lease** at `shared/_leases/<owner>--<workspace>` listing every versioned dir it activated; start a background refresher that re-touches the lease every 6h. |
| `31-extensions-prune.sh` | Reap versions nobody needs. A versioned dir is deleted only if it is not the newest for its id, not pinned by an image manifest, and not listed in any fresh lease (any workspace's). Leases untouched for `EXTENSIONS_LEASE_STALE_DAYS` (45) are treated as abandoned and removed. |

Leases live *inside* the host-bound cache, so every workspace's pruner sees
every other workspace's lease — a workspace on an older version is protected
by its own lease regardless of what image or manifest the pruning workspace
has. There is no time-based aging of extension versions themselves. A
workspace whose lease went stale (stopped for >45 days) simply re-downloads
what it needs on its next start. Knobs: `EXTENSIONS_PRUNE=0` disables the
pruner, `EXTENSIONS_PRUNE_DRY_RUN=1` logs without deleting,
`EXTENSIONS_INSTALL_LOCK_TIMEOUT` (180) is how many seconds an install waits
for another workspace's before going ahead unlocked. Tests:
`workspace-images/base-dev/tests/test-extensions-cache.sh` and
`test-extensions-install-lock.sh`.

### Extensions from GitHub releases

A manifest's `github` key maps an extension id to `owner/repo[@tag]`.
`25-extensions-install.sh` picks the newest stable release (only tags starting
with `<id>-v` when the repo has any), takes the asset for the machine's target
(`linux-x64`/`linux-arm64`, else `universal`, else one with no platform in its
name), checks the API's sha256 digest and the VSIX's id, and installs it. Each
install is recorded in `shared/_github/<asset id>`, and the version goes to
`~/.cache/workspace-extensions/github-pins`, which `30-extensions-activate.sh`
treats as the id's pin, so an upstream copy (for example a Continue update from
the editor UI) cannot replace it. There is no index file.

Continue (with the code-server clipboard patch) and `neils-themes` are built
here: each lives in `extensions/<id>/`, and `build-extensions.yaml` publishes it
as a release tagged `<id>-v<upstream>-coder.<N>`. Base-dev installs them with
`"github": {"<id>": "nyc-design/Coder-Workspaces"}`. The workflow's daily run
picks up new upstream releases. Adding an extension needs only a new folder
with an `extension.json`; see [`extensions/README.md`](extensions/README.md).
Test: `base-dev/tests/test-extensions-github.sh`.

`vnoc.vnoc` (V-NOC) bundles a native Rust binary, and upstream
([yaredtsy/vnoc](https://github.com/yaredtsy/vnoc)) publishes no `linux-arm64`
VSIX. `extensions/vnoc.vnoc/` builds upstream's latest stable tag for both
targets; its patch adds the `aarch64-unknown-linux-gnu` triple to upstream's
`scripts/package.mjs`. `"tag": "v0.5.0"` in its `extension.json` builds that
pre-release (it adds TypeScript) until upstream's stable release catches up.
Each release also carries upstream's standalone CLI as `vnoc-cli-<target>.tar.gz`,
and the base-dev Dockerfile installs `vnoc` from the newest one into `/usr/local/bin`.
V-NOC notes and tours replace the walkthrough, ShowMe, highlight and Codescape
tools; skills and the no-ID-markers rule: `workspace-images/base-dev/AGENT_TOOLS.md`.

`nyc-design.background-video` plays a video (MKV included) behind the UI, with a
side pane for its controls. `nyc-design.background-images` shows pictures or short
looping videos behind the whole window or single parts, shared by every
workspace. Both are built and released by
[VSX-Background-Video](https://github.com/nyc-design/VSX-Background-Video), with
one release tag per extension (`<id>-v<version>`), and installed through the
`github` key.

`nyc-design.tree-outline` shows an indented outline as a folder tree beside the
editor as you type, like tree.nathanfriend.com. It is released by
[VSX-Tree-Outline](https://github.com/nyc-design/VSX-Tree-Outline) with
`nyc-design.tree-outline-v<version>` tags and installed through the `github` key.

### Xcode Cloud from Linux (swift-dev)

Apple ships no Xcode Cloud CLI for Linux, only the App Store Connect REST API.
`swift-dev` bakes in [`asc`](https://github.com/rorkai/App-Store-Connect-CLI),
the third-party App Store Connect CLI, pinned and SHA-256 verified by
`workspace-images/swift-dev/scripts/install-asc.sh` (upstream's `curl
asccli.sh/install | bash` resolves "latest" at build time, so it isn't
reproducible). That gives a Linux workspace `asc xcode-cloud run/status/doctor`
plus products, workflows, build-runs, actions and artifacts — it can trigger and
monitor real Xcode Cloud builds without touching a Mac — as well as the
TestFlight and App Store release commands. Telemetry is disabled image-wide via
`ASC_TELEMETRY_DISABLED=1`.

Credentials are **not** in the image. `asc` credentials are dev-environment
secrets, so they follow the same route as `GH_PAT`: read from `coder-nt` by
`workspace-modules/workspace-secrets` and injected as container env by
`workspace-templates/project-workspace/main.tf`. `asc` has an environment fast
path, so `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_PRIVATE_KEY` (raw `.p8` PEM) are
enough — no `asc auth login`, no keychain, no config file. Verify with `asc auth
doctor`.

All three secrets must exist in `coder-nt` before the template is pushed. The
`google_secret_manager_secret_version` data sources are unconditional, so a
missing secret fails the plan for *every* workspace, not just swift-dev ones.
For the same reason these land in every workspace's environment regardless of
image: nothing ties the secrets to the image a workspace resolves to.

### Base agent tools and diagram skills

Base-dev now uses Node 22 and includes Qwen Code and Bailian (`bl`).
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
(`workspace-apps` `ai_usage_url`), replacing the per-vendor usage links and the
in-workspace `codexbar` CLI, which base-dev no longer installs.

Repo instruction files: `AGENTS.md` is canonical (short, links to detailed docs);
the base prompt tells agents never to create a separate `CLAUDE.md`. This repo's
`CLAUDE.md` predates that rule and is kept as-is.

### Design Tooling (vite-dev / fullstack-dev)
- The pen.dev VS Code extension (`highagency.pencildev`) + `pen interactive` CLI (`@pen.dev/cli`, which replaced the deprecated `@pencil.dev/cli`; it still ships a `pencil` alias) + `stitch-mcp` are bundled into `vite-dev` (and inherited by `fullstack-dev`). They are not installed in `base-dev` — frontend / design work happens on the vite lineage.
- Prefer the pen.dev CLI (`pen interactive`) as the primary interface for `.pen` automation and agent tasks. Agent-driven CLI use counts toward the pen.dev plan's agent days, the same as MCP.
- If pen.dev MCP tool calls fail or return no response, switch to CLI headless mode (`pen interactive -i input.pen -o output.pen`) and continue there.
- OpenPencil ([open-pencil/open-pencil](https://github.com/open-pencil/open-pencil)) is installed alongside as a secondary tool: the `openpencil` CLI (`@open-pencil/cli`) and the `.fig` editor extension (`macacagames.openpencil-vscode`). It reads `.pen` (inspect, lint, export) but can only write `.fig`; writing back to a `.pen` path overwrites it with `.fig` binary, so treat `.pen` as read-only there. This is not ZSeven-W/openpencil (`op`, `.op`), which is not installed.
- Excalidraw CLI: `vite-dev` installs the official `@excalidraw/cli` (`excalidraw`). Its `render`, `mermaid`, `diagram` and `check` commands need a browser and never download one, so `20-vite-init.sh` links Playwright's Chromium to `~/.local/bin/chromium`, and `EXCALIDRAW_BROWSER_PATH` points there. base-dev has the Excalidraw extension but deliberately no browser and no CLI.
- CodePen: `vite-dev` installs `cdpn` ([codepen-commander](https://www.npmjs.com/package/codepen-commander)) and a local `codepen` skill. `cdpn` clones Pens into a repo, serves them locally and pushes prototype Pens for the user to try. It reads `CODEPEN_API_KEY`, injected into every workspace from `coder-nt`. The API only reaches Pens in the user's own account, so reference Pens are forked and tagged `ref` first. The official CodePen MCP is in central config as `codepen` (`default_off`). The official CodePen extension is not installed: it can't sign in from code-server and its preview needs PRO. Live Preview (`ms-vscode.live-server`, base-dev) previews local HTML for every image.
- No `pencil-ready` / `pencil-close` pre-step is required.
- Playwright MCP uses its own `mcp-chromium-*` browser build (separate from standard `chromium-*`). Both are installed during workspace init in fullstack/vite images.
- Coder Agents can only see images returned as MCP image content; `execute`/`read_file` are text-only. `vite-dev/mcp.d/20-vite.json` adds a headless Playwright MCP server to the merged `/usr/local/share/workspace-mcp/mcp.json`, which `project-workspace` lists in `CODER_AGENT_EXP_MCP_CONFIG_FILES`; the workspace agent starts it when a chat attaches the workspace. Its own config file (`mcp.d/playwright/config.json`) is required because the image's `PLAYWRIGHT_MCP_CONFIG` points at the CLI's config, which may not exist.

### Shell Configuration
- Uses Starship prompt with Lion theme
- Workspace helpers are recipes in a global justfile: `just -g` lists them, `just -g <recipe>` runs one in the current directory (e.g. `push "msg"`, `update-from-main`, `justfile-template <file>`, `likec4-dev`). Each image adds recipes in `workspace-images/<image>/just.d/*.just`, COPY'd to `/usr/local/share/workspace-just.d/`; `14-global-justfile.sh` writes `~/.config/just/justfile` importing them all on every start. just rejects duplicate recipe names, so images add recipes rather than override them. Test: `base-dev/tests/test-global-justfile.sh`.
- Configurations only apply to new shell sessions (not current init context)
- Changes to `.bashrc` require `exec bash` or workspace restart to see effects
- `just -g justfile-template <filename>` downloads a selected shared Just template from `shared-assets/justfile-templates/` into the current directory (no filename lists them)
- `just -g excalidraw-template <filename>` manually syncs a selected shared Excalidraw library file from `shared-assets/excalidraw/` to `/home/coder/.excalidraw/library.excalidrawlib`
- Project `.devcontainer/devcontainer.json` customizations are applied by `28-project-customizations.sh`: `customizations.vscode.settings` deep-merges over base/image machine settings for code-server and VS Code Web; project extensions and recommendations still install into the shared OpenVSX cache. User settings remain untouched.
- The `neils-themes` extension (source in `extensions/nyc-design.neils-themes/`) contributes `Lunar Dark` and `Solarized Moon`
- `Solarized Moon` intentionally no longer overrides the integrated terminal ANSI palette, so Starship and other shell prompts that use ANSI named colors keep their own prompt styling
- Workspace creation no longer force-syncs Excalidraw library content from this repo; users opt in by running `just -g excalidraw-template`

## Working with This Repository

### Automated CI/CD Pipeline
- GitHub Actions automatically build and push multi-arch Docker images to GCP Artifact Registry
- Triggers on changes to `workspace-images/*/` directories or workflow files
- Uses native ARM64 and AMD64 runners for optimal performance
- Images pushed to `us-central1-docker.pkg.dev/coder-nt/workspace-images/`
- Tagged with both `:latest` and `:sha-{commit}` for version control

### Modifying Init Scripts
1. Edit the relevant script in `workspace-images/base-dev/init.d/` (01-11 for base concerns)
2. For language-specific init, edit `workspace-images/{image}/` init scripts
3. Push changes to trigger automatic Docker build via GitHub Actions
4. New images automatically available in the container registry
5. Test in new workspace to verify changes

### Adding New Language Support
1. Create new directory under `workspace-images/`
2. Write Dockerfile that extends base-dev
3. Add language-specific init script to `/usr/local/share/workspace-init.d/`
4. Copy GitHub Actions workflow from existing image, update IMAGE_NAME
5. Push changes to trigger automated build

### Manual Building (if needed)
- Use standard Docker build commands in each image directory
- Base image must be built first as foundation for others
- GitHub Actions preferred for consistency and multi-arch support

## Environment Variables

### Authentication
- `GH_TOKEN` or `GITHUB_PAT`: GitHub CLI authentication

### GCP Integration
Project secrets are no longer loaded at startup (secrets are moving to Doppler).
`just -g refresh-secrets [project]` fetches a project's secrets (default
`GOOGLE_CLOUD_PROJECT`, i.e. `coder-nt`) into `~/.secrets`; the `~/.bashrc` exports
read those files, so new terminals get the new values (the current one needs `source ~/.bashrc`).

## Important Implementation Notes

- Init scripts run in non-interactive shell context during workspace creation
- Shell configuration changes only affect future sessions, not current execution
- Docker daemon requires specific permission fixes in `/run` and `/var/run`
- Workspace Docker mode is isolated DinD via `sysbox-runc`; avoid mounting host `/var/run/docker.sock` in workspace containers
- `01-docker.sh` now handles stale or mounted docker socket paths and starts inner dockerd on `unix:///var/run/docker.sock`
- npm global install prefix is `/usr/local/share/npm-global` (shared by image-time and runtime installs as user `coder`)
- `base-dev` globally installs the core AI/dev CLIs (`codex`, `claude-code`, `gemini-cli`, `likec4`, `skills`, `gitnexus`, `distill`, `ctx7`) into `/usr/local/share/npm-global`. Frontend-only CLIs (`pen`, `openpencil`, `stitch-mcp`) live in `vite-dev` instead.
- `vite-dev` does not force a global `NODE_ENV`; project commands should set their own runtime mode
- Starship prompt changes won't be visible until new interactive shell starts

## GitHub Actions Workflow Details

### Multi-Architecture Build Strategy
- Builds native on ARM64 (`ubuntu-24.04-arm`) and AMD64 (`ubuntu-latest`) runners
- Uses `push-by-digest` to build each architecture separately
- Merges digests into single multi-arch manifest with `docker buildx imagetools create`
- Automatically cleans up individual digest versions to reduce registry clutter

### Build Chain
```
base-dev → python-dev → modeling-dev
base-dev → vite-dev → fullstack-dev
base-dev → cpp-dev
base-dev → rust-dev
base-dev → swift-dev
```

### Build Triggers
- **Path-based**: Changes to `workspace-images/{image-name}/**`, `workspace-images/python-shared/**`, or workflow files
- **Cascade**: Parent image builds trigger child image rebuilds via `workflow_run`
- **Manual**: `workflow_dispatch` for on-demand builds
- **Weekly fresh rebuild**: `build-base-dev.yaml` also runs on a weekly schedule (Mondays 05:30 UTC). Scheduled and manual runs build with `no-cache`; push builds reuse the GHA layer cache. A cached build replays the "install latest" layers, so only the uncached runs pick up new code-server, VS Code Web, apt packages and unpinned CLIs. The cascade then rebuilds the child images
- **Base OS**: `base-dev` is pinned to a dated `codercom/enterprise-base:ubuntu-noble-*` tag (Ubuntu 24.04). The plain `ubuntu-<date>` tags now track 26.04; moving to them is a deliberate migration, not a routine bump
- **Authentication**: Uses workload identity with `GCP_SA_KEY` secret

### Image Tagging Strategy
- `:latest` - Always points to most recent build
- `:sha-{7-char-commit}` - Specific commit-based tag for reproducibility

## GitHub Issue Automation

This repository includes an automated workflow for dispatching GitHub issues to AI coding agents running in Coder workspaces.

### How It Works

1. Create a GitHub issue describing a bug or feature
2. Label it with `coder-claude`, `coder-codex`, or `coder-gemini`
3. GitHub Actions automatically:
   - Finds or creates a Coder workspace for the repository
   - Dispatches a task to the selected AI agent
   - AI agent reviews the issue, creates a fix branch, and opens a PR
   - PR link is posted back to the issue

### Quick Start

```bash
# Deploy to your repositories
./scripts/deploy-issue-automation.sh my-repo-1 my-repo-2

# Or use the workflow directly
curl -o .github/workflows/coder-issue-automation.yaml \
  https://raw.githubusercontent.com/nyc-design/Coder-Workspaces/main/.github/workflows/coder-issue-automation.yaml
```

**Required Secrets:**
- `CODER_URL`: Your Coder deployment URL
- `CODER_SESSION_TOKEN`: From `coder token create --lifetime 8760h --name "GitHub Actions"`

**Full Documentation:** [CODER_ISSUE_AUTOMATION.md](CODER_ISSUE_AUTOMATION.md)

## Common Tasks

- **Update base tools**: Modify `base-dev/Dockerfile` or specific `init.d/*.sh` script, push to trigger build
- **Update Python packages**: Edit `workspace-images/python-shared/scripts/install-python.sh` (rebuilds both python-dev and fullstack-dev)
- **Update language-image extensions/settings**: Edit the relevant `workspace-images/<image>/extensions.d/*.json` or `settings.d/*.json` (Tier 2 manifest). Extension entries are either bare ids (`"publisher.name"` — track the newest **stable** release, queried from the registry on each workspace start; OpenVSX's `latest` alias can be a nightly pre-release, so `latest_openvsx()` filters on the v2 query API's `preRelease` flag and only falls back to `latest` for extensions that publish no stable builds, e.g. GitLens) or pinned (`"publisher.name@1.2.3"` — exact version). Installs land in host-bound shared caches at `~/.vscode-extensions/shared/` (OpenVSX, used by both editors) and `~/.vscode-extensions/vscode-web/` (Marketplace, vscode-web only), so versions persist across workspaces. `30-extensions-activate.sh` then resolves exactly one active version per manifest id (the pin if present, else the highest version number) and symlinks only that into each editor's own extensions dir, so a workspace only sees the extensions its manifest requested and never has multiple versions of one extension to choose from. UI-installed updates are promoted into the shared cache on next workspace start; manifest pins (if any) re-assert on the start after that. See "Shared extension cache lifecycle" (under Key Architecture Concepts) for how old versions are reaped.
- **Add language support**: Create new image directory, copy/modify GitHub Actions workflow
- **Debug build issues**: Check GitHub Actions logs, verify GCP authentication
- **Debug init issues**: Check `/tmp/workspace-init.log` for script execution output. Each `[init-runner]` line carries the script's start time or duration, and code-server only launches once the whole pipeline has finished
- **Test shell config**: Use `exec bash` or restart workspace to see prompt changes
- **Troubleshoot secrets**: Verify GCP authentication works, then rerun `just -g refresh-secrets <project>`
- **Monitor builds**: Watch GitHub Actions for build status and multi-arch manifest creation

This repository follows Docker best practices and Coder workspace patterns. All changes should maintain backward compatibility and follow the established initialization flow.

<!-- gitnexus:start -->
# GitNexus — Code Intelligence

This project is indexed by GitNexus as **Coder-Workspaces** (613 symbols, 665 relationships, 4 execution flows). Use the GitNexus MCP tools to understand code, assess impact, and navigate safely.

> If any GitNexus tool warns the index is stale, run `npx gitnexus analyze` in terminal first.

## Always Do

- **MUST run impact analysis before editing any symbol.** Before modifying a function, class, or method, run `gitnexus_impact({target: "symbolName", direction: "upstream"})` and report the blast radius (direct callers, affected processes, risk level) to the user.
- **MUST run `gitnexus_detect_changes()` before committing** to verify your changes only affect expected symbols and execution flows.
- **MUST warn the user** if impact analysis returns HIGH or CRITICAL risk before proceeding with edits.
- When exploring unfamiliar code, use `gitnexus_query({query: "concept"})` to find execution flows instead of grepping. It returns process-grouped results ranked by relevance.
- When you need full context on a specific symbol — callers, callees, which execution flows it participates in — use `gitnexus_context({name: "symbolName"})`.

## Never Do

- NEVER edit a function, class, or method without first running `gitnexus_impact` on it.
- NEVER ignore HIGH or CRITICAL risk warnings from impact analysis.
- NEVER rename symbols with find-and-replace — use `gitnexus_rename` which understands the call graph.
- NEVER commit changes without running `gitnexus_detect_changes()` to check affected scope.

## Resources

| Resource | Use for |
|----------|---------|
| `gitnexus://repo/Coder-Workspaces/context` | Codebase overview, check index freshness |
| `gitnexus://repo/Coder-Workspaces/clusters` | All functional areas |
| `gitnexus://repo/Coder-Workspaces/processes` | All execution flows |
| `gitnexus://repo/Coder-Workspaces/process/{name}` | Step-by-step execution trace |

## CLI

| Task | Read this skill file |
|------|---------------------|
| Understand architecture / "How does X work?" | `.claude/skills/gitnexus/gitnexus-exploring/SKILL.md` |
| Blast radius / "What breaks if I change X?" | `.claude/skills/gitnexus/gitnexus-impact-analysis/SKILL.md` |
| Trace bugs / "Why is X failing?" | `.claude/skills/gitnexus/gitnexus-debugging/SKILL.md` |
| Rename / extract / split / refactor | `.claude/skills/gitnexus/gitnexus-refactoring/SKILL.md` |
| Tools, resources, schema reference | `.claude/skills/gitnexus/gitnexus-guide/SKILL.md` |
| Index, status, clean, wiki CLI commands | `.claude/skills/gitnexus/gitnexus-cli/SKILL.md` |

<!-- gitnexus:end -->
