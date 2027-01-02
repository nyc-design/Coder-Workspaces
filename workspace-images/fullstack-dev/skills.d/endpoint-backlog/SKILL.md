---
name: endpoint-backlog
description: Work through a service's tasks on the Backlog.md board of a full-stack project, and set that board up with one task per endpoint, labelled by service and route with a milestone per stage, plus one task per service for its database models and one for its contracts. Use when the user gives you a service, route or endpoint to work on, when the scaffold is ready to go on the board, and when endpoints are added or removed afterwards. This skill adds to the backlog-md skill; read that one first.
---

# Endpoint tasks on the Backlog.md board

Read the `backlog-md` skill first. It covers where the board is, the `BACKLOG_CWD` prefix every command needs, who may write a task, and how a task is worked on. If the board already has your service's tasks, go to "Work through a service".

## What goes on the board

- **One task per endpoint**, titled with the function name, the method and the path, such as `create_save_slot: POST /slots`. The source of the list is the `# Endpoints` section of each service's capability note, checked against the `# STUB:` markers in the route files. The two must agree before you create tasks.
- **One task per service for filling in the database models, and one for the contracts** (see "Fill in the models and contracts" in `endpoint-scaffold`). Every endpoint task of that service depends on both. Skip a task when the service has no such classes, or when the user has agreed to their fields and they are merged.
- **One task per page or modal of the web app**, which depends on the endpoint tasks of that page's route in the backend for frontend.

Do not create a task per capability. The CAP lines stay in the notes, and an endpoint task carries its capabilities as acceptance criteria.

## Labels, milestones and fields

| Field | Value |
|---|---|
| Labels | The service's folder name, as `backlog-md` requires, such as `saves_api`. Then the route as `route:<name>`, such as `route:saves`. Then `endpoint`, `models`, `contracts` or `page`, for the kind of task. |
| Acceptance criteria | One `--ac` per CAP line that names this endpoint, with the line's text and its consumer, such as "Client API: Create an empty save slot". |
| References | `--ref` the route file and the capability note. |
| Dependencies | An endpoint task: `--dep` the service's models and contracts tasks, and the tasks of the endpoints in this endpoint's `calls` lines in the note. A contracts task: `--dep` the contracts tasks of the services its service calls, so the board offers the called services first. |
| Milestone | The stage the endpoint is working towards: `Outlined`, `Implemented` or `Reviewed`. |

Create the three milestones once with `backlog milestone add <name>`.

## Stages and statuses

The stage marker above the function in the route file is the truth about an endpoint's stage; the board follows the marker and never the other way round. The `implementation-outline` skill defines the stages.

| Marker in the code | Task |
|---|---|
| `STUB` | To Do, milestone `Outlined`. In Progress once an agent is writing the outline. |
| `OUTLINED` (the user agreed to the outline) | Milestone `Implemented`. |
| `IMPLEMENTED` (code under every step, checks pass, pull request open) | In Review, milestone `Reviewed`. |
| `IMPLEMENTED` or `REVIEWED`, and the pull request is merged | Done, because other tasks wait for the merged code. `REVIEWED` still needs the user's word. |

One task follows its endpoint through all stages. If the user wants the outline of a whole route agreed before any implementation starts, give the route one extra task "Outline the <Route> Route" that the route's endpoint tasks depend on.

## Create the tasks

1. Run `check_capabilities.py` from the `capability-map` skill on the notes, and list the `# STUB:` markers with `grep -rn "^# STUB:" services/`. Fix any disagreement between notes and route files first.
2. Show the user the planned tasks as a table of service, route, endpoint and dependencies, and wait for agreement. A project can have hundreds of endpoints, so ask which services or routes to put on the board first.
3. Create the models and contracts tasks, called services first, then the endpoint tasks in dependency order, so each `--dep` names a task that exists. Use a short script that loops over the endpoint lists and runs `backlog task create` once per endpoint; never write the task files by hand.
4. Push the board, and give the user the board's link.
5. Add to the project's `AGENTS.md`: "An agent that works on a service follows 'Work through a service' in the endpoint-backlog skill."

## Work through a service

Once the scaffold is merged, one agent takes all tasks of a service. When the user leads, the user starts one chat per service, and naming the service makes its tasks yours. When an agent leads, it hands out one service per subagent, within the limit of the `coder-subagents` skill, and only the lead moves tasks to Done.

Repeat these steps, in every chat and after every compaction, until the service has no open task:

1. **Bring your tasks up to date.** List them with `BACKLOG_CWD=<board> backlog task list -l <service> --plain`. Move a task in In Review to Done when its pull request is merged (`gh pr view <URL> --json state`). Finish a task you have In Progress before you claim another.
2. **Take the next ready task.** `BACKLOG_CWD=<board> backlog task list --ready --status "To Do" -l <service> --plain` lists the tasks that can start. Requests from other services come first, then the models, the contracts, and the endpoints route by route.
3. **Do the task** as "Working on one task" in `backlog-md` describes, including claiming it and pushing the board. Models and contracts follow "Fill in the models and contracts" in `endpoint-scaffold`, and endpoints follow `implementation-outline`.
4. **Change the marker and the task together** at every stage of an endpoint, as the table above says. When you wait for the user's agreement, say so in the task's notes.
5. **When no task is ready,** look up what the blocked ones depend on. If such a task is In Review and its pull request is merged, move it to Done, also when it belongs to another service. Otherwise tell the user which task or pull request you are waiting for, and end your turn. Never start a blocked task.

**When you need something from another service,** such as a missing contract field, do not change its code or its tasks. Create a task with that service's label that says what you need and why, and tell the user, because separate chats cannot message each other. Make your own task depend on the new one. `--dep` replaces the whole list, so repeat the existing dependencies.

## Later changes

Create the task of a new endpoint in the same change that adds it to the note and the route file. Archive the task of a removed endpoint, with the reason in its final summary. For a renamed or moved endpoint, edit the task's title and labels.
