---
name: fullstack-workflow
description: The order in which a full-stack project (web app, backend for frontend, internal services) goes from the user's written descriptions to finished code, and which skill does each step. Use when starting a full-stack project, when resuming one and deciding what to do next, when the user asks what phase the project is in or what comes next, and before design work on services, user flows, capabilities, wireframes, endpoints, models, contracts or the endpoint backlog.
---

# Full-stack workflow

A full-stack project is designed from the user's descriptions down to endpoints before any endpoint is implemented. Each step produces a small artifact the user can review, and the next step is derived from that artifact. This skill gives the order and says how to find the step a project is at. Each step's own skill has the details, so read that skill before doing the step.

## The steps

| # | Step | Result in the repository | Skill |
|---|---|---|---|
| 1 | The user describes the pages, actions and user flows in plain paragraphs. | A document in `docs/` written by the user | none; do not rewrite the user's text |
| 2 | List the services. The user writes the list, or you propose one. | `docs/services.md`: file tree and status table | `service-scaffold` |
| 3 | Scaffold the services folder. | Every service starts, answers a health check and has one test; no routes | `service-scaffold` |
| 4 | Draw the major user flows as simple sequence diagrams. | `docs/user-flows/<flow>.md`, one Mermaid diagram each | `user-flow-diagrams` |
| 5 | List capabilities per consumer, draw wireframes with the capabilities as callouts, then group the capabilities into routes and endpoints. | One capability note per service with CAP lines and an `# Endpoints` section; `.excalidraw/` drawings whose callouts are filled from the notes | `capability-map` |
| 6 | Scaffold database models, then contracts, then route files with one stub per endpoint. | Models, contracts and `# STUB:` functions that answer 501 | `endpoint-scaffold` |
| 7 | Put the endpoints on the board. | One Backlog.md task per endpoint, labelled by service and route, with a milestone per stage | `endpoint-backlog`, on top of `backlog-md` |
| 8 | Outline, implement and review each endpoint. | Markers move from `STUB` to `OUTLINED`, `IMPLEMENTED` and `REVIEWED` | `implementation-outline` |
| 9 | Build each page against its route, then test the flows end to end. | Pages that use types generated from the OpenAPI document | the frontend rules of the base prompt |

If the project keeps a LikeC4 model, the model follows the artifacts and does not replace them: services after step 3, dynamic views after step 4, routes and endpoints after steps 5 and 6. See `likec4-modeling`.

## Find the current step

A project's `AGENTS.md` usually names the phase. If it does not, look for the artifacts in order and stop at the first one that is missing or incomplete:

1. Is there a service list, and does `services/` have a folder for every service in it?
2. Does `docs/user-flows/` have a diagram for each major action of the user's descriptions?
3. Does every service have a capability note? Do the notes have an `# Endpoints` section, or do their lines still say `#unmapped`?
4. Does every endpoint of the notes have a `# STUB:` function, and do the models and contracts those functions name exist?
5. Does the board have a task for every endpoint?
6. Which stage markers do the route files carry? `grep -rhoE "^# (STUB|OUTLINED|IMPLEMENTED|REVIEWED):" services/ | sort | uniq -c` counts them.

Tell the user which step you found and why, before starting work on it. Services need not be at the same step, so answer per service when they differ.

## Rules that hold in every step

- **Each step feeds the next, not the reverse.** Capabilities come from the descriptions and flows, and endpoints come from capabilities. Do not derive capabilities from route files or pull requests that already exist; use those only to check that nothing was forgotten.
- **Show the user each artifact before deriving the next from it.** The steps are cheap to review on purpose. A changed capability costs one line now and several files after step 6.
- **A change enters at the earliest artifact it affects** and is carried forward from there. For example, a new action on a page is added to the capability note, then drawn on the wireframe, then the endpoint list, the stub, the contract and the task follow. Do not restart the workflow for a small change, and do not patch only the last artifact.
- **The web app calls one service, the backend for frontend, whose routes follow the pages and their actions.** Internal services follow their resources. Never copy the internal routes into the backend for frontend.
- **Generated text is regenerated, never edited by hand.** That applies to the callouts of the wireframes, to clients and to frontend types.
- **Record the project's choices in its `AGENTS.md`** in a line or two each: where the service list, the flows and the capability notes are, and the commands that check them.

A project that is not full-stack, such as one service or a command-line tool, does not need this workflow. Use the phases of the base prompt there.
