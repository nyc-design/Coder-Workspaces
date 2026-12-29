# Notes on single images: modeling-dev, swift-dev, esp-dev and the vite lineage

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
- Excalidraw library: every workspace shares one library file, `~/.excalidraw/library.excalidrawlib`, which is mounted from the host. The machine setting `excalidraw.workspaceLibraryPath` points the Excalidraw editor at that file. The setting is a path relative to the open folder, so its value climbs to the root with `../` and then names the file. The editor therefore shows the library in its Library panel, and writes back what the user adds or deletes there. The editor applies the setting only to a drawing inside a folder that the window has open; any other drawing gets the extension's private library. `excalidraw-lib` (base-dev, `scripts/excalidraw-lib`) is the same library for agents: `list`, `sheet` (a picture of the items with their names), `place` (copy an item into a drawing), `import <owner>/<name>` from libraries.excalidraw.com, `rename` and `remove`. The starting set is `workspace-images/base-dev/excalidraw-libraries/`, whose README lists the upstream libraries. `15-excalidraw-library.sh` runs `excalidraw-lib seed` at start, which adds each shipped item once and records its id in `~/.excalidraw/seeded-item-ids.json`, so an item the user deleted is not added again. `seed` replaces a library that is still the single file this repository shipped before, in which half the items had no name. An item added in the editor has no name until someone runs `excalidraw-lib rename`. Close open drawings before changing the library with `excalidraw-lib`, because an open editor writes its own copy of the library back when the user next changes it.
- CodePen: `vite-dev` installs `cdpn` ([codepen-commander](https://www.npmjs.com/package/codepen-commander)) and a local `codepen` skill. `cdpn` clones Pens into a repo, serves them locally and pushes prototype Pens for the user to try. It reads `CODEPEN_API_KEY`, injected into every workspace from `coder-nt`. The API only reaches Pens in the user's own account, so reference Pens are forked and tagged `ref` first. The official CodePen MCP is in central config as `codepen` (`default_off`). The official CodePen extension is not installed: it can't sign in from code-server and its preview needs PRO. Live Preview (`ms-vscode.live-server`, base-dev) previews local HTML for every image.
- No `pencil-ready` / `pencil-close` pre-step is required.
- Playwright MCP uses its own `mcp-chromium-*` browser build (separate from standard `chromium-*`). Both are installed during workspace init in fullstack/vite images.
- Coder Agents can only see images returned as MCP image content; `execute`/`read_file` are text-only. `vite-dev/mcp.d/20-vite.json` adds a headless Playwright MCP server to the merged `/usr/local/share/workspace-mcp/mcp.json`, which `project-workspace` lists in `CODER_AGENT_EXP_MCP_CONFIG_FILES`; the workspace agent starts it when a chat attaches the workspace. Its own config file (`mcp.d/playwright/config.json`) is required because the image's `PLAYWRIGHT_MCP_CONFIG` points at the CLI's config, which may not exist.

## ESP firmware (esp-dev)

`esp-dev` extends `cpp-dev` with ESP-IDF and the tools for building, emulating and flashing ESP32, ESP32-S3 and ESP32-S31 firmware. It is ESP-only on purpose. Other microcontroller families use a different compiler, SDK, flasher and emulator (for example the Arm toolchain with STM32Cube, Zephyr or the Pico SDK, flashed through OpenOCD or probe-rs and emulated in Renode), so one image for all of them would be very large and mostly unused. A second family would get its own image.

ESP-IDF is copied from Espressif's `espressif/idf:<tag>` image into `/opt/esp`, without its 2.2 GB of git history; ESP-IDF's CMake reads the `version.txt` that the Dockerfile writes instead. The Dockerfile reproduces what `export.sh` sets as plain `ENV`, so agent shells and the ESP-IDF extension see ESP-IDF without sourcing anything. The ESP32-S31 is a preview target in ESP-IDF 6.1, so it needs `idf.py --preview set-target esp32s31`.

There are three emulators, and each one fits a different test:

| Emulator | Chips | What it adds |
|---|---|---|
| Espressif's QEMU (`idf.py qemu`) | ESP32, ESP32-S3 | CPU, flash, PSRAM, UART, eFuses; no Wi-Fi or Bluetooth. pytest-embedded drives it through `--embedded-services idf,qemu`. |
| [esp-emu](https://github.com/espressif/esp-emulator) | ESP32, ESP32-S3, ESP32-S31 (and C3, C5, C6, H2, P4) | Wi-Fi station mode and BLE. `--exit-on <text>` stops it when the text appears, but a timeout also exits with 0, so tests grep the output. |
| [Wokwi](https://wokwi.com) (`wokwi-cli`) | most ESP32 chips | Whole circuits with sensors and displays, simulated in Wokwi's cloud. |

Wokwi stays on the free plan, which allows 50 simulation minutes per 30 days, so it is not used in automated CI. `wokwi-cli` reads `WOKWI_CLI_TOKEN`. Create a CI token at wokwi.com, store it as the secret `WOKWI_CLI_TOKEN` in `coder-nt`, then run `just -g refresh-secrets` in the workspace.

A board on the user's Mac or Windows PC is flashed from the browser. The user opens code-server in Chrome or Edge, because Safari has no Web Serial, and runs **ESP-IDF-Web: Flash** after `idf.py build`. The `espressif.esp-idf-web` extension reads `build/flasher_args.json` and flashes through Web Serial, and code-server's workbench iframe allows the `serial` permission. When the editor runs in a browser, the ESP-IDF extension's own Flash and Monitor commands call the ESP-IDF-Web commands. The fallback needs esptool on the user's computer: `esp_rfc2217_server -v -p 4000 <port>` shares the port, and `coder ssh -R 4000:localhost:4000 <workspace>` tunnels it to the `ESPPORT` the image sets. The RFC2217 fallback does not support a chip's native USB port (USB-Serial-JTAG or USB-OTG), because esptool cannot see the port's USB IDs over the network. The `esp-workspace` skill describes the manual-boot workaround for that case.

To bump ESP-IDF, change `ARG ESP_IDF_TAG` and then the versioned paths in the `ENV` block (`IDF_PYTHON_ENV_PATH`, `ESP_ROM_ELF_DIR`, `OPENOCD_SCRIPTS` and `PATH`). Print the new values with `docker run --rm espressif/idf:<tag> python3 /opt/esp/idf/tools/idf_tools.py export --format key-value`. The build runs `esp-smoke-check`, which fails when the `ENV` and ESP-IDF disagree, and which builds `hello_world` for each chip and boots it in QEMU and esp-emu. ESP-IDF, esp-emu and wokwi-cli are pinned in the Dockerfile; `check-upstream-releases.yaml` does not bump them, and the esp-emu and wokwi-cli pins include a SHA-256 per architecture.

Espressif's documentation MCP server (`https://mcp.espressif.com/docs`) is not wired in, because it needs a per-user OAuth login and is limited to 40 requests per hour. The image installs the community `esp-idf` and `esp-idf-components` skills from `pedrominatel/awesome-esp-ai` and its own `esp-workspace` skill.
