# CI, image builds and common tasks

## Working with This Repository

### Automated CI/CD Pipeline
- GitHub Actions automatically build and push multi-arch Docker images to the GitHub Container Registry (GHCR)
- Triggers on changes to `workspace-images/*/` directories or workflow files
- Uses native ARM64 and AMD64 runners for optimal performance
- Images pushed to `ghcr.io/nyc-design/workspace-images/<image>`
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
4. Copy a small caller such as `.github/workflows/build-rust-dev.yaml` and change its name, paths and `image` input
5. Push changes to trigger automated build

### Manual Building (if needed)
- Use standard Docker build commands in each image directory
- Base image must be built first as foundation for others
- GitHub Actions preferred for consistency and multi-arch support

## GitHub Actions Workflow Details

### Shared Image Build
- `build-workspace-image.yaml` holds every build step for the images under `workspace-images/`
- Each `build-<image>.yaml` only sets the triggers and calls it with the image name. Two optional inputs exist: `no-cache` (used by `base-dev`) and `free-disk-space` (used by `esp-dev`)
- Do not rename a `build-<image>.yaml` workflow's `name:`, because child images find their parent by that name in `workflow_run`
- The `host-services/` images still have their own complete workflows

### Changes to `main`
- The `Protect main` ruleset requires a pull request (no approval needed) and blocks force pushes and deleting the branch. It has no exceptions, so it also applies to admins and to workflows
- `check-upstream-releases.yaml` therefore opens and merges its own pull request for version bumps
- Secret scanning push protection refuses a push that contains a recognised key. Remove the key from the commit instead of bypassing the block

### Multi-Architecture Build Strategy
- Builds native on ARM64 (`ubuntu-24.04-arm`) and AMD64 (`ubuntu-latest`) runners
- Uses `push-by-digest` to build each architecture separately
- Merges digests into single multi-arch manifest with `docker buildx imagetools create`
- Automatically cleans up individual digest versions to reduce registry clutter

### Build Chain
```
base-dev → python-dev → modeling-dev
base-dev → vite-dev → fullstack-dev
base-dev → cpp-dev → esp-dev
base-dev → rust-dev
base-dev → swift-dev
```

### Build Triggers
- **Path-based**: Changes to `workspace-images/{image-name}/**`, `workspace-images/python-shared/**`, or workflow files
- **Cascade**: Parent image builds trigger child image rebuilds via `workflow_run`
- **Manual**: `workflow_dispatch` for on-demand builds
- **Weekly fresh rebuild**: `build-base-dev.yaml` also runs on a weekly schedule (Mondays 05:30 UTC). Scheduled and manual runs build with `no-cache`; push builds reuse the GHA layer cache. A cached build replays the "install latest" layers, so only the uncached runs pick up new code-server, VS Code Web, apt packages and unpinned CLIs. The cascade then rebuilds the child images
- **Base OS**: `base-dev` is pinned to a dated `codercom/enterprise-base:ubuntu-noble-*` tag (Ubuntu 24.04). The plain `ubuntu-<date>` tags now track 26.04; moving to them is a deliberate migration, not a routine bump
- **Authentication**: The workflow logs in to GHCR with its own `GITHUB_TOKEN`

### Image Tagging Strategy
- `:latest` - Always points to most recent build
- `:sha-{7-char-commit}` - Specific commit-based tag for reproducibility

## Common Tasks

- **Update base tools**: Modify `base-dev/Dockerfile` or specific `init.d/*.sh` script, push to trigger build
- **Update Python packages**: Edit `workspace-images/python-shared/scripts/install-python.sh` (rebuilds both python-dev and fullstack-dev)
- **Update language-image extensions/settings**: Edit the relevant `workspace-images/<image>/extensions.d/*.json` or `settings.d/*.json` (Tier 2 manifest). Extension entries are either bare ids (`"publisher.name"` — track the newest **stable** release, queried from the registry on each workspace start; OpenVSX's `latest` alias can be a nightly pre-release, so `latest_openvsx()` filters on the v2 query API's `preRelease` flag and only falls back to `latest` for extensions that publish no stable builds, e.g. GitLens) or pinned (`"publisher.name@1.2.3"` — exact version). Installs land in host-bound shared caches at `~/.vscode-extensions/shared/` (OpenVSX, used by both editors) and `~/.vscode-extensions/vscode-web/` (Marketplace, vscode-web only), so versions persist across workspaces. `30-extensions-activate.sh` then resolves exactly one active version per manifest id (the pin if present, else the highest version number) and symlinks only that into each editor's own extensions dir, so a workspace only sees the extensions its manifest requested and never has multiple versions of one extension to choose from. UI-installed updates are promoted into the shared cache on next workspace start; manifest pins (if any) re-assert on the start after that. See "Shared extension cache lifecycle" in [extensions.md](extensions.md) for how old versions are reaped.
- **Add language support**: Create new image directory and a small caller of `build-workspace-image.yaml`
- **Debug build issues**: Check GitHub Actions logs
- **Debug init issues**: Check `/tmp/workspace-init.log` for script execution output. Each `[init-runner]` line carries the script's start time or duration, and code-server only launches once the whole pipeline has finished
- **Test shell config**: Use `exec bash` or restart workspace to see prompt changes
- **Troubleshoot secrets**: Verify GCP authentication works, then rerun `just -g refresh-secrets <project>`
- **Monitor builds**: Watch GitHub Actions for build status and multi-arch manifest creation
