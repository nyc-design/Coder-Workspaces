---
name: git-worktrees
description: Work in your own git worktree so several agents can change one repository in the same workspace without touching each other's files. Use before your first edit in any task that changes code, and when resuming such a task.
---

# Git worktrees

Several agents may work in this workspace at once, each on its own branch and PR. The main checkout at `/workspaces/<repo>` stays on the default branch: no agent edits it, and you must not edit another agent's worktree. Each agent works in its own worktree, even when it seems to be alone.

## 1. Create or reuse your worktree

Run these from the main checkout. The path is `/workspaces/worktrees/<branch>/<repo>`, with `/` in the branch name replaced by `-`. For example, branch `feat/billing-api` in repo `shop` gets `/workspaces/worktrees/feat-billing-api/shop`. The editor's Better Worktrees extension creates worktrees at the same path (its `betterWorktrees.worktreePathTemplate` setting), and Scopes Manager relies on that layout, so do not invent another one.

```bash
git worktree list                     # a resumed task may already have its worktree
git fetch origin
# New branch from the default branch:
git worktree add -b feat/billing-api /workspaces/worktrees/feat-billing-api/shop origin/main
# Existing branch or PR branch (git tracks origin/<branch> automatically):
git worktree add /workspaces/worktrees/feat-billing-api/shop feat/billing-api
```

Use the repository's real default branch if it is not `main`. Git refuses to check out a branch that another worktree already has; that means another agent owns the branch, so ask the user. A worktree that `git worktree list` shows at an older path, such as `/workspaces/shop-feat-billing-api`, is still yours to reuse; do not move it.

## 2. Work only inside it

- Pass the worktree path as the working directory of every command, and use absolute paths under it for file tools. Commands default to the main checkout otherwise.
- Tell sub-agents the worktree path, and tell them to work only there.
- A new worktree has only tracked files. Install dependencies with the project's package manager. Copy untracked local config, such as `.env`, from the main checkout only when the project needs it.
- Untracked tool state stays in the main checkout and describes the default branch. The GitNexus index is an example; check its results against your branch.

## 3. Share the machine

- Before starting a server, pick a port that nothing is listening on (`ss -ltn`), and report the port you used.
- Give Docker Compose a unique project name, e.g. `COMPOSE_PROJECT_NAME=shop-feat-billing-api`, so containers and volumes do not collide.
- Stop only processes and containers that you started.

## 4. Clean up

After the PR merges, or when the user abandons the work, remove your worktree from the main checkout, along with the local branch:

```bash
git worktree remove /workspaces/worktrees/feat-billing-api/shop
git branch -d feat/billing-api
```

`git worktree remove` leaves the empty `/workspaces/worktrees/feat-billing-api` folder behind; remove it with `rmdir` if nothing else is in it. Never remove another agent's worktree. `git worktree prune` only clears entries whose folders are already gone.
