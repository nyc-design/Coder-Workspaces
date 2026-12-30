---
name: fullstack-workflow
description: The order in which a full-stack project (web app, backend for frontend, internal services) goes from the user's written descriptions to finished code, and which skill does each step. Use when starting a full-stack project, when resuming one and deciding what to do next, when the user asks what phase the project is in or what comes next, and before design work on services, user flows, capabilities, wireframes, endpoints, third-party APIs and dependencies, the LikeC4 model, models, contracts or the endpoint backlog.
---

# Full-stack workflow

A full-stack project is designed from the user's descriptions down to endpoints before any endpoint is implemented. Each step's own skill has the details, so read that skill before doing the step.

## The steps

| # | Step | Result in the repository | Skill |
|---|---|---|---|
| 1 | The user describes the pages, actions and user flows in plain paragraphs. | A document in `docs/` written by the user | none; do not rewrite the user's text |
| 2 | List the services. The user writes the list, or you propose one. | `docs/services.md`: file tree and status table | `service-scaffold` |
| 3 | Scaffold the services folder. | Every service starts, answers a health check and has one test; no routes | `service-scaffold` |
| 4 | Draw the major user flows as simple sequence diagrams. | `docs/user-flows/<flow>.md`, one Mermaid diagram each | `user-flow-diagrams` |
| 5a | List what each page and modal needs from the Client API, the backend for frontend. No endpoints yet. | The Client API's capability note, with CAP lines that say `#unmapped` | `capability-map` |
| 5b | Draw the wireframes of the pages and modals, with those capabilities as callouts. | `.excalidraw/` drawings whose callouts are filled from the note | `capability-map` |
| 5c | Work out which internal services those capabilities need, and list what each service must provide. | One capability note per internal service, with CAP lines that say `#unmapped` | `capability-map` |
| 5d | Group each internal service's capabilities into routes and endpoints. | Endpoint labels and an `# Endpoints` section in the internal services' notes | `capability-map` |
| 5e | Work back from the internal endpoints to the Client API's routes and endpoints. | Endpoint labels and an `# Endpoints` section in the Client API's note | `capability-map` |
| 5f | Show the Client API's endpoints on the wireframes. | Callouts that name endpoints | `capability-map` |
| 5g | Map the third-party APIs and runtime dependencies each endpoint needs. | One third-party note per service with DEP lines | `capability-map` |
| 6 | Set up the LikeC4 model from the capability notes and the flow diagrams. | `.likec4/`: an element per service, page, route, endpoint and collection, and one `Flow:` dynamic view per user flow; the model validates | `likec4-modeling` |
| 7 | Scaffold database models, then contracts, then route files with one stub per endpoint. | Models, contracts and `# STUB:` functions that answer 501 | `endpoint-scaffold` |
| 8 | Put the endpoints on the board. | One Backlog.md task per endpoint, labelled by service and route, with a milestone per stage | `endpoint-backlog`, on top of `backlog-md` |
| 9 | Outline, implement and review each endpoint. | Markers move from `STUB` to `OUTLINED`, `IMPLEMENTED` and `REVIEWED` | `implementation-outline` |
| 10 | Build each page against its route, then test the flows end to end. | Pages that use types generated from the OpenAPI document | the frontend rules of the base prompt |

**The user checks each of the steps 5a to 5g before the next one starts**, because a correction to a page or a wireframe changes everything after it. Record the agreed step in the phase line of the project's `AGENTS.md`, because the notes and drawings do not show whether the user has agreed them.

Do not set up the LikeC4 model before step 6, because every regrouping would redraw it.

**The capability notes, wireframes and LikeC4 model stay current for the life of the project**, also when an agent works on a single service or page (see "Keep it current" in `capability-map`). The diagrams of step 4 do not, because the model's `Flow:` views replace them.

## Find the current step

A project's `AGENTS.md` usually names the phase. If it does not, look for the artifacts in order and stop at the first one that is missing or incomplete:

1. Is there a service list, and does every service in it have a folder with code?
2. Before the LikeC4 model exists: does `docs/user-flows/` have a diagram for each major action of the user's descriptions?
3. Which of the results of steps 5a to 5g exist? Lines that still say `#unmapped` and a missing `# Endpoints` section mean that a note is not grouped yet.
4. Does `.likec4/` have an element for every route and endpoint of the notes and a `Flow:` view for every major flow, and does `likec4 validate --json .likec4` pass?
5. Does every endpoint of the notes have a `# STUB:` function, and do the models and contracts those functions name exist?
6. Does the board have a task for every endpoint?
7. Which stage markers do the route files carry? `grep -rhoE "^# (STUB|OUTLINED|IMPLEMENTED|REVIEWED):" services/ | sort | uniq -c` counts them.

Tell the user which step you found and why, before starting work on it. If it is one of the steps 5b to 6 and nothing says that the user agreed the step before it, ask for that check first. Services need not be at the same step, so answer per service when they differ.

## Rules that hold in every step

- **Each step feeds the next, not the reverse.** Do not derive capabilities from route files or pull requests that already exist; use those only to check that nothing was forgotten.
- **Show the user each artifact before deriving the next from it.** A changed capability costs one line now and several files after step 7.
- **A change enters at the earliest artifact it affects** and is carried forward through the steps from there. For example, a new action on a page starts in the Client API's capability note. Do not restart the workflow for a small change, and do not patch only the last artifact.
- **The web app calls one service, the Client API, whose routes follow the pages and their actions.** Internal services follow their resources. Never copy the internal routes into the Client API.
- **Generated text is regenerated, never edited by hand.** That applies to the callouts of the wireframes, to clients and to frontend types.
- **Record the project's choices in its `AGENTS.md`** in a line or two each: where the service list, the flows, the capability notes and the LikeC4 model are, and the commands that check them.

A project that is not full-stack, such as one service or a command-line tool, does not need this workflow. Use the phases of the base prompt there.
