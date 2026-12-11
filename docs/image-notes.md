# Notes on single images: modeling-dev, swift-dev and the vite lineage

## Modeling Image Integration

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
See [MODELING_WORKSPACE.md](../MODELING_WORKSPACE.md) for validation limits and integration prerequisites.

## Xcode Cloud from Linux (swift-dev)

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

## Design Tooling (vite-dev / fullstack-dev)
- The pen.dev VS Code extension (`highagency.pencildev`) + `pen interactive` CLI (`@pen.dev/cli`, which replaced the deprecated `@pencil.dev/cli`; it still ships a `pencil` alias) + `stitch-mcp` are bundled into `vite-dev` (and inherited by `fullstack-dev`). They are not installed in `base-dev` — frontend / design work happens on the vite lineage.
- Prefer the pen.dev CLI (`pen interactive`) as the primary interface for `.pen` automation and agent tasks. Agent-driven CLI use counts toward the pen.dev plan's agent days, the same as MCP.
- If pen.dev MCP tool calls fail or return no response, switch to CLI headless mode (`pen interactive -i input.pen -o output.pen`) and continue there.
- OpenPencil ([open-pencil/open-pencil](https://github.com/open-pencil/open-pencil)) is installed alongside as a secondary tool: the `openpencil` CLI (`@open-pencil/cli`) and the `.fig` editor extension (`macacagames.openpencil-vscode`). It reads `.pen` (inspect, lint, export) but can only write `.fig`; writing back to a `.pen` path overwrites it with `.fig` binary, so treat `.pen` as read-only there. This is not ZSeven-W/openpencil (`op`, `.op`), which is not installed.
- Excalidraw CLI: `vite-dev` installs the official `@excalidraw/cli` (`excalidraw`). Its `render`, `mermaid`, `diagram` and `check` commands need a browser and never download one, so `20-vite-init.sh` links Playwright's Chromium to `~/.local/bin/chromium`, and `EXCALIDRAW_BROWSER_PATH` points there. base-dev has the Excalidraw extension but deliberately no browser and no CLI.
- CodePen: `vite-dev` installs `cdpn` ([codepen-commander](https://www.npmjs.com/package/codepen-commander)) and a local `codepen` skill. `cdpn` clones Pens into a repo, serves them locally and pushes prototype Pens for the user to try. It reads `CODEPEN_API_KEY`, injected into every workspace from `coder-nt`. The API only reaches Pens in the user's own account, so reference Pens are forked and tagged `ref` first. The official CodePen MCP is in central config as `codepen` (`default_off`). The official CodePen extension is not installed: it can't sign in from code-server and its preview needs PRO. Live Preview (`ms-vscode.live-server`, base-dev) previews local HTML for every image.
- No `pencil-ready` / `pencil-close` pre-step is required.
- Playwright MCP uses its own `mcp-chromium-*` browser build (separate from standard `chromium-*`). Both are installed during workspace init in fullstack/vite images.
- Coder Agents can only see images returned as MCP image content; `execute`/`read_file` are text-only. `vite-dev/mcp.d/20-vite.json` adds a headless Playwright MCP server to the merged `/usr/local/share/workspace-mcp/mcp.json`, which `project-workspace` lists in `CODER_AGENT_EXP_MCP_CONFIG_FILES`; the workspace agent starts it when a chat attaches the workspace. Its own config file (`mcp.d/playwright/config.json`) is required because the image's `PLAYWRIGHT_MCP_CONFIG` points at the CLI's config, which may not exist.
