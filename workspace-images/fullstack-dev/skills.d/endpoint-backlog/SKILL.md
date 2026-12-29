---
name: endpoint-backlog
description: Put a full-stack project's scaffolded endpoints on the Backlog.md board as one task per endpoint, labelled by service and route, with a milestone per stage of the implementation outline and dependencies on the models and contracts. Use after route files, models and contracts are scaffolded, when the user asks to set up the backlog for endpoints or for the implementation stages, and when endpoints are added or removed afterwards. This skill adds to the backlog-md skill; read that one first.
---

# Endpoint tasks on the Backlog.md board

Read the `backlog-md` skill first. It covers where the board is, the `BACKLOG_CWD` prefix every command needs, who may write a task, and how a task is worked on. This skill only says which tasks a full-stack project gets once its endpoints are scaffolded (see `endpoint-scaffold`), so that the board shows how far each endpoint and each route has come.

## What goes on the board

- **One task per endpoint**, titled with the function name, the method and the path, such as `create_save_slot: POST /slots`. The source of the list is the `# Endpoints` section of each service's capability note, checked against the `# STUB:` markers in the route files. The two must agree before you create tasks.
- **One task per service for the database models, and one for the contracts**, when the user has not yet agreed to them. Every endpoint task of that service depends on both. If they are agreed and merged, create no such tasks.
- **One task per page or modal of the web app**, which depends on the endpoint tasks of that page's route in the backend for frontend.

Do not create a task per capability. The CAP lines stay in the notes, and an endpoint task carries its capabilities as acceptance criteria.

## Labels, milestones and fields

| Field | Value |
|---|---|
| Labels | The service's folder name, as `backlog-md` requires, such as `saves_api`. Then the route as `route:<name>`, such as `route:saves`. Then `endpoint`, `models`, `contracts` or `page`, for the kind of task. |
| Acceptance criteria | One `--ac` per CAP line that names this endpoint, with the line's text and its consumer, such as "Client API: Create an empty save slot". |
| References | `--ref` the route file and the capability note. |
| Dependencies | `--dep` the service's models and contracts tasks, and the endpoint tasks of other services that this endpoint calls. An endpoint of the backend for frontend depends on the internal endpoints behind its "through <Service>" capabilities. |
| Milestone | The stage the endpoint is working towards: `Outlined`, `Implemented` or `Reviewed`. |

List the board's existing labels before adding one, as `backlog-md` describes, and reuse them. Create the three milestones once with `backlog milestone add <name>`. Then `backlog task list -l saves_api`, `-l route:saves` and `-m Outlined` give the user the views by service, by route and by stage.

## Stages and statuses

The stage marker above the function in the route file is the truth about an endpoint's stage; the board follows the marker and never the other way round. The `implementation-outline` skill defines the stages.

| Marker in the code | Task |
|---|---|
| `STUB` | To Do, milestone `Outlined`. In Progress once an agent is writing the outline. |
| `OUTLINED` (the user agreed to the outline) | Milestone `Implemented`. |
| `IMPLEMENTED` (code under every step, checks pass, pull request open) | In Review, milestone `Reviewed`. |
| `REVIEWED` (the user reviewed the code, and the pull request is merged) | Done. |

One task follows its endpoint through all stages, so the task's history shows the outline, the agreement and the implementation together. If the user wants the outline of a whole route agreed before any implementation starts, give the route one extra task "Outline the <Route> Route" that the route's endpoint tasks depend on.

## Create the tasks

1. Run `check_capabilities.py` from the `capability-map` skill on the notes, and list the `# STUB:` markers with `grep -rn "^# STUB:" services/`. Fix any disagreement between notes and route files first.
2. Show the user the planned tasks as a table of service, route, endpoint and dependencies, and wait for agreement. A project can have hundreds of endpoints, so ask which services or routes to put on the board first.
3. Create the models and contracts tasks, then the endpoint tasks in dependency order, so each `--dep` names a task that exists. Use a short script that loops over the endpoint lists and runs `backlog task create` once per endpoint; never write the task files by hand.
4. Push the board, and give the user the board's link.

When an endpoint is added later, create its task in the same change that adds it to the note and the route file. When an endpoint is removed, archive its task and say so in the task's final summary. When an endpoint is renamed or moved to another route, edit the task's title and labels instead of creating a new task.
