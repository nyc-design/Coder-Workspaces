---
name: service-scaffold
description: Turn the user's descriptions of pages, actions and user flows into a list of services, then scaffold the services folder so every service starts, answers a health check and has one passing test, with no routes yet. Use at the start of a full-stack project, when the user asks for a service list or a services scaffold, and when a service is added to or removed from an existing project.
---

# Service list and services scaffold

Every service needs a folder with a little code before the design continues, because the capability notes attach to those folders. V-NOC refuses a folder without a Python, TypeScript or JavaScript file, so a README alone is not enough. Scaffold every service on the default branch, including one whose routes someone is already developing on another branch.

## The service list

If the user has not given a service list, propose one from their descriptions, usually in `docs/`, and wait for their agreement before creating folders.

- Start with one web app and the backend for frontend, which is the only service the web app calls.
- Add an internal service for each area that owns its own data or talks to its own outside system, such as saved files, credentials or a machine agent. Split a service only when the descriptions show a different owner of data, a different scaling need or a different outside caller.
- Add one shared package for what every service will need, such as settings, authentication, database access, and the contracts and clients of routes that another service calls.
- For each service, write one sentence on what the service owns and who calls it. Name programs that live in another repository, such as an agent on the user's machine, and say where they live.

Write the list to `docs/services.md` as a file tree plus a status table with one row per service (folder, status, owner of the open work). If the project already has such a document, update that one.

## The scaffold

Use the project's own layout if `AGENTS.md` or an existing service defines one. Otherwise use this one:

```
pyproject.toml                  uv workspace; every Python service is a member
services/
  frontend/
  backend/
    <project>_shared/           the shared package
    <service>_api/
      README.md                 what the service owns, who calls it, how to run it
      pyproject.toml
      app/main.py               FastAPI app with GET /healthz only
      app/{api,core,models,services}/    each with an empty __init__.py
      tests/test_main.py        one test: GET /healthz returns 200
```

1. Create the folders in your own worktree (see `git-worktrees`). Create the frontend with `pnpm create vite services/frontend --template react-ts`, then add Biome and Vitest and the scripts `typecheck`, `check`, `test` and `build`.
2. Create the shared package with `uv init --lib services/backend/<project>_shared`. Then create each backend service with `just -g scaffold-service <service>_api "<what it owns and who calls it>"`. The command registers the service with uv and Ruff, runs its test and checks that V-NOC sees it. It keeps existing files, so it also completes a folder that has only a README.
3. List the folder of every Python package, including the shared one, in the project's `.vscode/settings.json`, and make sure Git does not ignore that file. Without the list the Testing pane finds no tests, because every service imports itself as `app`. Name the repository's folder in the interpreter path, because the services ignore the plain `${workspaceFolder}`:

   ```json
   "python.defaultInterpreterPath": "${workspaceFolder:<repository>}/.venv/bin/python",
   "python-envs.pythonProjects": [{ "path": "services/backend/saves_api" }]
   ```

   Set `"postCreateCommand": "uv sync --all-packages --frozen"` in `.devcontainer/devcontainer.json`, so every workspace start creates the `.venv` that the editor needs.

4. Keep it light and add nothing else yet. Routes, models and contracts come from `capability-map` and `endpoint-scaffold`. Settings, authentication, database access, clients and Dockerfiles come with the first endpoint that needs them.
5. Run `uvx ruff check` and `uvx ruff format --check`, and the frontend's `pnpm typecheck`, `pnpm check` and `pnpm build`.
6. Run `vnoc show <folder>` for the frontend, the shared package and any service the command did not create. "no file" means that V-NOC sees no code there, so add the missing files. V-NOC does not read Go, Rust, C# or Swift, so put the notes of such a service on the `services` folder, with its name in the title.
7. Add to `AGENTS.md`, in a few lines, where the service list is, the layout of a service and the commands that check one.

When a service is added later, repeat steps 1 to 6 for that service alone and add its row to the service list. When a service is folded into another, remove its folder, its row, its client and its mentions in the documents in the same change.
