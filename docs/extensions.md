# Editor extensions: the shared cache and GitHub-release installs

## Shared extension cache lifecycle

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
| `31-extensions-prune.sh` | Reap versions nobody needs. A versioned dir is deleted only if it is not the newest for its id, not pinned by an image manifest, and not listed in any fresh lease (any workspace's). Leases untouched for `EXTENSIONS_LEASE_STALE_DAYS` (2) are treated as abandoned and removed. |

Leases live *inside* the host-bound cache, so every workspace's pruner sees
every other workspace's lease — a workspace on an older version is protected
by its own lease regardless of what image or manifest the pruning workspace
has. There is no time-based aging of extension versions themselves. Deleting
a workspace leaves its lease behind, and the 2-day expiry is what frees the
versions only that workspace used. A workspace whose lease went stale (stopped
for more than 2 days) simply re-downloads what it needs on its next start. Knobs: `EXTENSIONS_PRUNE=0` disables the
pruner, `EXTENSIONS_PRUNE_DRY_RUN=1` logs without deleting,
`EXTENSIONS_INSTALL_LOCK_TIMEOUT` (180) is how many seconds an install waits
for another workspace's before going ahead unlocked. Tests:
`workspace-images/base-dev/tests/test-extensions-cache.sh` and
`test-extensions-install-lock.sh`.

## Extensions from GitHub releases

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
with an `extension.json`; see [`extensions/README.md`](../extensions/README.md).
Test: `base-dev/tests/test-extensions-github.sh`.

`extensions/ms-python.python/` repackages the Python extension so that only the
Testing pane's refresh button searches for tests. Upstream also searches on
every window load, environment change and save, with one pytest process per
project at once, and has no setting for it. Nine projects filled four CPUs for
about ten seconds per search.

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

`extensions/backlog.md/` is not an editor extension. It builds the Backlog.md
CLI (`backlog`) from [MrLesk/Backlog.md](https://github.com/MrLesk/Backlog.md)
with upstream's own `scripts/build.ts`, and publishes one
`backlog.md-<version>-<target>.tar.gz` per target (`"asset_type": "tar.gz"`).
The base-dev Dockerfile installs `backlog` from the newest release. The patch
lets `backlog browser` answer through the workspace's Coder link: upstream
trusts only loopback host names with an `http://` origin, and its maintainer
has declined reverse-proxy support (issues #716 and #1103). The patch also
trusts the host that `VSCODE_PROXY_URI` gives for the server's port, together
with that host's `https://` origin. `build.sh` runs `smoke-test.sh` on every
build, so a new upstream release that breaks the patch publishes nothing.
The Backlog.md VS Code extension needs no patch, because it reads the task
files itself and never calls this server.
`"pin": "v1.57.4"` keeps the build on 1.57.4. Backlog.md 2.0 rewrites a 1.x
board's files on its first command, renames `backlog instructions` to
`backlog agent-instructions`, drops `init --agent-instructions`, and the VS
Code extension (0.4.0) still targets 1.57.4. Moving to 2.0 means updating
the pin, `smoke-test.sh` and the backlog-md skill together.

`nyc-design.background-video` plays a video (MKV included) behind the UI, with a
side pane for its controls. `nyc-design.background-images` shows pictures or short
looping videos behind the whole window or single parts, shared by every
workspace. `nyc-design.background-particles` draws animated particles behind the
UI. All three are built and released by
[VSX-Background-Video](https://github.com/nyc-design/VSX-Background-Video), with
one release tag per extension (`<id>-v<version>`), and installed through the
`github` key.

`nyc-design.tree-outline` shows an indented outline as a folder tree beside the
editor as you type, like tree.nathanfriend.com. It is released by
[VSX-Tree-Outline](https://github.com/nyc-design/VSX-Tree-Outline) with
`nyc-design.tree-outline-v<version>` tags and installed through the `github` key.

## Commit messages

Commit Genie (`joygqz.commit-genie`) adds a button to the Source Control panel that
writes a commit message from the diff. It calls Claude Haiku 5.5 through OmniRoute.
Its address, model and key are machine settings in `settings.d/10-base.json`. The key
is written there as `${env:COMMIT_MESSAGE_API_KEY}`, and `26-settings-apply.sh` replaces
it with the value of that environment variable when the workspace starts. Any other
machine setting can use `${env:NAME}` in the same way.

The same file hides two other commit message buttons. `gitlens.ai.enabled` turns off
GitLens's AI features, and `scm.showInputActionButton` hides the button inside the
message box, which only starts GitHub Copilot setup. Commit Genie cannot use the place
inside the message box, because VS Code reserves it for extensions it has approved.

The keybindings in the same file add these shortcuts to code-server. The first two work
while the side bar shows Source Control, even when the cursor is in the editor. They then
replace the editor's own uses of those keys, such as "Insert Line Above".

The shortcuts are refreshed at every workspace start, and shortcuts you add yourself are
kept. To turn one off for good, add an entry with the same key and a minus sign before
the command, because a deleted default comes back.

| Mac | Windows and Linux | What it does |
|---|---|---|
| Cmd+Alt+Enter | Ctrl+Alt+Enter | Writes a commit message with Commit Genie |
| Cmd+Shift+Enter | Ctrl+Shift+Enter | Saves and stages every file, writes the message, commits and syncs |
| Ctrl+Cmd+P | Ctrl+Alt+P | Pushes |
| Ctrl+Cmd+L | Ctrl+Alt+U | Pulls |
| Ctrl+Cmd+S | Ctrl+Alt+X | Syncs, which pulls and then pushes |
| Cmd+Shift+J | Ctrl+Alt+J | Searches all symbols |
| Cmd+Shift+W | Ctrl+Alt+W | Adds a Code Feedback note |

The computer running the browser decides which column applies, not the workspace. In a
manifest, `cmd` means the Windows key outside a Mac, so every shortcut needs a second entry
with `!isMac` in its `when`. `tests/test-settings-apply.sh` fails when one is missing.

Some letters differ from the Mac ones. Several Linux desktops lock the screen with
Ctrl+Alt+L, and Background Video uses Ctrl+Alt+S. Chrome and Edge close the window with
Ctrl+Shift+W and open developer tools with Ctrl+Shift+J.

The commit shortcut refreshes Git before it stages, because VS Code only stages changes it
has already noticed and could miss an edit made a moment ago. It stages before it writes the
message, because Commit Genie cannot see new files until they are staged. When several repositories are open, both message shortcuts write to the first
one, but the button writes to the repository it belongs to.

## Tab style

`workbench.experimental.modernUIEditorTabStyle` is `pill` because of a VS Code bug in
Safari. With the default connected tabs, menus in the side bar are cut off at its edge.
VS Code 1.152 is planned to fix this (microsoft/vscode#353621), so remove the setting
once code-server and VS Code Web include that version.
