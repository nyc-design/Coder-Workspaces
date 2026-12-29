---
name: service-scaffold
description: Turn the user's descriptions of pages, actions and user flows into a list of services, then scaffold the services folder so every service starts, answers a health check and has one passing test, with no routes yet. Use at the start of a full-stack project, when the user asks for a service list or a services scaffold, and when a service is added to or removed from an existing project.
---

# Service list and services scaffold

The scaffold exists so that the design steps that follow have a real folder for every service: capability notes attach to the folders, the architecture model points at them, and later pull requests fill them in. Scaffold every service in the list on the default branch, including a service whose routes someone is already developing on another branch.

## The service list

The input is the user's descriptions of pages, actions and user flows, usually in `docs/`. The user may give the service list too; otherwise propose one and wait for their agreement before creating folders.

- Start with one web app and one service that the web app calls, which is the backend for frontend. The web app calls no other service.
- Add an internal service for each area that owns its own data or talks to its own outside system, such as saved files, credentials or a machine agent. Prefer few services; split one only when the descriptions show a different owner of data, a different scaling need or a different outside caller.
- Add one shared package for what every service needs: settings, authentication, database access, the contracts of routes that another service calls, and generated clients.
- For each service, write one sentence on what the service owns and who calls it. Name programs that live in another repository, such as an agent on the user's machine, and say where they live.

Write the list to `docs/services.md` as a file tree plus a status table with one row per service (folder, status, owner of the open work). If the project already has such a document, update that one.

## The scaffold

Use the project's own layout if `AGENTS.md` or an existing service defines one. Otherwise use this one:

```
pyproject.toml                  uv workspace; every Python service is a member
services/
  frontend/                     Vite + React + TypeScript, pnpm, Biome, Vitest
  backend/
    <project>_shared/           the shared package
    <service>_api/
      README.md                 what the service owns, who calls it, how to run it
      pyproject.toml
      app/main.py               FastAPI app with GET /healthz only
      app/api/                  one <name>_route.py per route, added later
      app/core/  app/models/  app/services/
      docs/                     documents about this service alone
      tests/test_routes.py      one test: GET /healthz returns 200
```

1. Create the folders in your own worktree (see `git-worktrees`). Create the frontend with `pnpm create vite services/frontend --template react-ts`, then add Biome and Vitest and the scripts `typecheck`, `check`, `test` and `build`.
2. Give every backend service the same `app/main.py`, `pyproject.toml` and health test, and add the service to the workspace members and to the linter's source list in the root `pyproject.toml`.
3. Do not add routes, database models or contracts. They come from the capability map (`capability-map`) and are scaffolded by `endpoint-scaffold`.
4. Run `uv sync --all-packages`, `uv run pytest` in each service, `uvx ruff check` and `uvx ruff format --check`, and the frontend's `pnpm typecheck`, `pnpm check` and `pnpm build`.
5. Add to `AGENTS.md`, in a few lines, where the service list is, the layout of a service and the commands that check one.

When a service is added later, repeat steps 1 to 4 for that service alone and add its row to the service list. When a service is folded into another, remove its folder, its row, its client and its mentions in the documents in the same change.
