# Architecture: images, init scripts and the workspace container

This repository contains Docker build files and initialization scripts for Coder workspace images. It provides standardized development environments with pre-configured tooling and automated setup scripts.

## Repository Structure

```
.github/workflows/         # GitHub Actions for automated Docker builds
├── build-base-dev.yaml   # Multi-arch build for base development image
├── build-extensions.yaml # Builds extensions/<id> into GitHub releases
├── build-cpp-dev.yaml    # C++ development image build
├── build-esp-dev.yaml    # ESP32 firmware image build (after cpp-dev)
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
├── esp-dev/              # ESP32 firmware (ESP-IDF, QEMU, esp-emu, wokwi-cli; extends cpp-dev)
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

## Docker Image Hierarchy
```
base-dev (core tools, Docker, Git, GCP, AI CLIs)
├── python-dev (uses python-shared/scripts/install-python.sh)
│   └── modeling-dev (Python + Blender)
├── vite-dev (Node.js, npm globals, Playwright)
│   └── fullstack-dev (uses python-shared/scripts/install-python.sh + fastapi/uvicorn)
├── cpp-dev
│   └── esp-dev (ESP-IDF + every ESP toolchain, QEMU, esp-emu, wokwi-cli)
├── rust-dev (rustup stable + clippy + rustfmt + cargo-binstall)
├── swift-dev (swift.org Linux toolchain + SwiftLint + asc; no Apple SDKs)
└── playwright-dev
```

## Initialization System
- Modular init scripts in `workspace-images/base-dev/init.d/` are COPY'd to `/usr/local/share/workspace-init.d/`
- `run-workspace-inits` runner iterates `workspace-init.d/*.sh` in sorted order
- Numbering convention: `01-12` base-dev core, `20-29` language-specific, `30-39` composite
- Language-specific scripts placed in `/usr/local/share/workspace-init.d/` by child Dockerfiles
- Auto-executed by Coder agent on workspace startup

### Base-dev Init Scripts (01-11)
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
| `15-backlog-board.sh` | Serve the workspace's Backlog.md board again with `just -g backlog-board`, when exactly one board exists under `/workspaces/worktrees/backlog` |
| `28-project-customizations.sh` | Layer project devcontainer settings and install project extension recommendations |

## Workspace container (project-workspace)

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
behaviour: [`workspace-templates/project-workspace/README.md`](../workspace-templates/project-workspace/README.md).

Shared modules are fetched from `main` on every workspace build, including by
workspaces still on an older template version. Change them compatibly, and do
not remove `workspace-envbuilder` or rename `workspace-runtime` inputs until no
workspace is on an envbuilder template version.

## Shared Install Scripts
- `workspace-images/python-shared/scripts/install-python.sh` — Python apt + pip packages used by both python-dev and fullstack-dev (build-time, root install)
- Eliminates duplication: both images COPY and RUN the same script

## Shell Configuration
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
- `base-dev` globally installs the core AI/dev CLIs (`codex`, `claude-code`, `gemini-cli`, `likec4`, `skills`, `gitnexus`, `distill`, `ctx7`, `backlog`) into `/usr/local/share/npm-global`. Frontend-only CLIs (`pen`, `openpencil`, `stitch-mcp`) live in `vite-dev` instead.
- `vite-dev` does not force a global `NODE_ENV`; project commands should set their own runtime mode
- Starship prompt changes won't be visible until new interactive shell starts
