# Extensions built by this repo

Each folder here is one editor extension that this repo builds and publishes as a GitHub release. A folder is a patched copy of an upstream extension, such as `Continue.continue` with the code-server clipboard patch, or an upstream extension built for a platform its author does not ship, or an extension whose source lives here, such as `nyc-design.neils-themes`. The folder name is the extension id (`publisher.name`). One folder, `backlog.md`, builds a patched CLI instead of an extension; see [docs/extensions.md](../docs/extensions.md).

## Installing any extension from GitHub releases

Workspaces install release VSIX files the same way they install from Open VSX or the Marketplace: by naming the extension in an `extensions.d/*.json` manifest. The `github` key maps an extension id to the repository whose releases carry its VSIX. An optional `@<tag>` pins one release.

```json
{"github": {
  "Continue.continue": "nyc-design/Coder-Workspaces",
  "nyc-design.neils-themes": "nyc-design/Coder-Workspaces",
  "some.extension": "owner/repo@v1.2.0"
}}
```

`25-extensions-install.sh` asks the GitHub API for the repository's releases and ignores drafts and pre-releases. When some release tags start with `<id>-v`, only those count, because one repository (this one) publishes several extensions. The newest published release wins. Inside that release the installer takes the asset whose name contains the machine's target (`linux-x64` or `linux-arm64`), then one containing `universal`, then one with no platform in its name. For example, an asset named `my-extension-0.2.0.vsix` matches on every machine. The installer checks the asset's sha256 digest from the API, refuses a VSIX whose `package.json` names a different id, and installs it into the shared cache.

The installed version is written to the pins file (`~/.cache/workspace-extensions/github-pins`), and `30-extensions-activate.sh` treats it as that id's pin. That stops an upstream copy of the same id, such as one installed from the Extensions view, from replacing the release build. If GitHub cannot be reached, the previous pin stays in place. Set `GH_TOKEN` or `GITHUB_TOKEN` to raise the API rate limit or to read private repositories.

## How a folder here becomes a release

`.github/workflows/build-extensions.yaml` runs on pushes to `main` that touch `extensions/`, once a day, and on demand. It calls `ci.sh plan` to work out each folder's version, which is `<upstream version>+coder.<N>`. N is the number of commits that touched the folder, so every change to a folder produces a new build. A build whose tag (`<id>-v<upstream>-coder.<N>`) already exists is skipped. The daily run therefore only builds something when an upstream extension has a new stable release, because a workflow in another owner's repository cannot trigger ours.

Each new build becomes its own release with one `<id>-<upstream>-coder.<N>-<target>.vsix` per target. The installer only looks at `.vsix` assets, so a release can carry other files. Releases are published with `--latest=false`, so the repository's "latest" badge is not moved by extension builds. Pull requests run the same builds but publish nothing. A manifest installs the result with `"<id>": "nyc-design/Coder-Workspaces"` under `github`.

## Adding a folder

Create `extensions/<publisher.name>/extension.json`, then add the id to a manifest's `github` map. The workflow finds the new folder without any other change.

```json
{"upstream": {"github": "owner/repo"}, "targets": ["linux-x64", "linux-arm64"]}
```

- `upstream` says where the source comes from. `{"github": "owner/repo"}` clones the tag of upstream's latest stable GitHub release. Adding `"tag": "v0.5.0"` builds that tag, even a pre-release, until upstream's latest stable release is at least as new; from then on the stable releases are built again, so the line can be deleted later. `"pin": "v1.57.4"` instead builds exactly that tag and ignores newer releases until the line is changed. `{"openvsx": "publisher.name"}` tracks the newest stable Open VSX version and needs a `build.sh`. `{"local": true}` builds the folder itself, and the version comes from its `package.json`.
- `targets` is `["universal"]` for platform-independent extensions, or a list such as `["linux-x64", "linux-arm64"]`. Each `linux-arm64` build runs on an ARM runner.
- `asset_type` (optional) is the built file's extension, `vsix` by default. `backlog.md` uses `tar.gz`, because it builds a CLI. Its release has no VSIX, so no workspace installs it as an extension.
- `patches/*.patch` (optional) are applied with `git apply` to the fetched source. A patch that no longer applies fails the build, so workspaces keep the last good release.
- `build.sh` (optional) replaces the default build. It receives `TARGET`, `UPSTREAM_VERSION`, `VERSION`, `SOURCE_DIR` and `OUT`. Any other file it writes into `OUT`'s folder is published in the same release under its own name, so the name must contain the target. `vnoc.vnoc` publishes upstream's standalone CLI this way, as `vnoc-cli-<target>.tar.gz`, which the base-dev image installs as `vnoc`. Without `build.sh`, `ci.sh build` runs `npm ci` when there is a `package-lock.json`, sets the version, and runs `vsce package --no-dependencies`, which also runs the `vscode:prepublish` script (for example an esbuild bundle).
- `test-*.sh` files in the folder run in the workflow's plan job.

To try a build locally, run `ci.sh fetch <id> <ref> <src>` and then `ci.sh build <id> <target> <upstream> <version> <src> <out.vsix>`.
