# Coder-Workspaces

This repository builds the Coder workspace images, the workspace templates and their Terraform modules, the editor extensions we patch or write, the host services, and the central config for Coder Agents. This file is the only repo instruction file; `CLAUDE.md` is a symlink to it. Keep it short and put detail in `docs/`.

## Where things are

- `workspace-images/<image>/`: one Docker image per folder. `base-dev` is the parent of every other image.
- `workspace-templates/` and `workspace-modules/`: the Coder templates and the Terraform modules they share.
- `extensions/<publisher.name>/`: editor extensions built here and published as GitHub releases. `extensions/backlog.md/` builds our patched `backlog` CLI the same way, and the base-dev image installs it from that release.
- `host-services/`: docker-compose snippets for services on the host VM.
- Coder's HTML page loads are rewritten by Traefik to add the iPhone viewport fix and the `host-services/coder-theme` CSS and floating theme switcher; stop the `coder-theme` container to see stock Coder.
- `coder-agents-config/`: providers, models, MCP servers, skills and prompts for Coder Agents, synced on merge.

## Read before changing

| Area | Doc |
|---|---|
| Images, init scripts, the workspace container, shell setup | [docs/architecture.md](docs/architecture.md) |
| Agent prompts, skills, MCP servers, RTK, central config | [docs/agent-tooling.md](docs/agent-tooling.md), [workspace-images/base-dev/AGENT_TOOLS.md](workspace-images/base-dev/AGENT_TOOLS.md), [coder-agents-config/README.md](coder-agents-config/README.md) |
| Extension cache and GitHub-release extensions | [docs/extensions.md](docs/extensions.md), [extensions/README.md](extensions/README.md) |
| modeling-dev, swift-dev, esp-dev, design tools in vite-dev | [docs/image-notes.md](docs/image-notes.md) |
| Image builds, CI and common tasks | [docs/ci-and-workflows.md](docs/ci-and-workflows.md) |
| The `project-workspace` template | [workspace-templates/project-workspace/README.md](workspace-templates/project-workspace/README.md) |

## Rules that are easy to break

- An image folder adds its files through `init.d/`, `extensions.d/`, `settings.d/`, `skills.d/`, `skills-install.d/`, `just.d/`, `mcp.d/` and its system prompt file. Put new files there instead of adding `COPY` lines, because `install-workspace-layer` installs the whole folder as one layer.
- When a change needs the user to do or remember something in a workspace, such as a shortcut or a keyword to type, add one short line to that image's `guide.md`. `~/WORKSPACE-GUIDE.md` is built from those files.
- Keep each image under about 60 layers. Sysbox cannot start an image with about 70 or more.
- Init scripts run in sorted file name order, so the number prefix decides when a script runs. The ranges are in [docs/architecture.md](docs/architecture.md).
- Image builds must not call `api.github.com` without a token, because runners are rate limited. Resolve versions from a `releases/latest` redirect or `git ls-remote`.
- Images are built and pushed only from `main`. A pull request does not build an image, so say so when an image change is untested.
- Workspaces fetch `workspace-modules/` from `main` on every build, including workspaces on old template versions. Change module inputs compatibly.
- Every commit that touches `extensions/<id>/` publishes a new release of that extension after merge.
- `base-dev` has no browser on purpose. Browser tools belong in `vite-dev`.
- The `coder-agents-config` sync only adds and updates. Removing an item from a file does not remove it from Coder.
- LLM requests go from Traefik straight to OmniRoute and nothing compresses them. Headroom, a compression proxy, was removed on 2026-12-25 because agents fetched most of the cut text back. Read "No compression layer" in [host-services/README.md](host-services/README.md) before adding one.
- Secrets are never baked into an image or committed. The repository is public, so also keep firewall rules and Tailscale names out of it.
- When you add to a skill, prune it in the same change: merge the new rule into the text it affects, and remove what it replaces, repeats or no longer needs. Compare `wc -w` before and after, and explain any growth in the pull request.
- Keep Logic Review details in `implementation-outline/logic-review.md` so agents load them only when outlining. The upstream V-NOC skills refresh on install, so put tour-specific guidance in the local wrappers.

## Tests

Run the scripts that cover your change: `workspace-images/base-dev/tests/test-*.sh`, `extensions/*/test-*.sh`, and `python3 -m unittest discover -s coder-agents-config/tests` (it skips without `yq` and `envsubst`). `test-agent-tools.yaml` runs the base-dev tests on pull requests.

<!-- gitnexus:start -->
# GitNexus — Code Intelligence

This project is indexed by GitNexus as **Coder-Workspaces** (425 symbols, 413 relationships, 1 execution flows). Use the GitNexus MCP tools to understand code, assess impact, and navigate safely.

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