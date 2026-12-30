---
name: fullstack-workflow
description: The order in which a full-stack project (web app, backend for frontend, internal services) goes from the user's written descriptions to finished code, and which skill does each step. Use when starting a full-stack project, when resuming one and deciding what to do next, when the user asks what phase the project is in or what comes next, and before design work on services, user flows, capabilities, wireframes, endpoints, third-party APIs and dependencies, the LikeC4 model, models, contracts or the endpoint backlog.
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

Step 5 keeps this order. It starts with the pages, because the user can judge best what a page must do. The wireframes come before the internal services, because seeing the capabilities on the screens usually adds, removes or moves some, and the services' notes would have to follow. The internal endpoints come before the Client API's, because each Client API endpoint is built from the internal endpoints it calls. The third parties come last, because a DEP line names an endpoint. Write down a third party you notice in an earlier step as a candidate in the third-party note, without a line.

**The user checks each of the steps 5a to 5g before the next one starts.** Show the result, end your turn, and go on only when the user has said that it is right. Then record the agreed step in the phase line of the project's `AGENTS.md`, because the notes and drawings do not show whether the user has agreed them.

The LikeC4 model is not set up before step 6, because until the routes and endpoints are agreed it would be redrawn with every regrouping. From step 6 on it is the canonical picture of the architecture and stays in step with the repository: every later change to a service, route, endpoint, collection or flow changes the model in the same commit or pull request. `likec4-modeling` says how.

## Find the current step

A project's `AGENTS.md` usually names the phase. If it does not, look for the artifacts in order and stop at the first one that is missing or incomplete:

1. Is there a service list, and does `services/` have a folder for every service in it?
2. Does `docs/user-flows/` have a diagram for each major action of the user's descriptions?
3. Does the Client API have a capability note? Does every page and modal in it have a wireframe? Does every internal service have a capability note? Do the internal services' notes have an `# Endpoints` section, or do their lines still say `#unmapped`? Does the Client API's note have one? Do the callouts name its endpoints? Does every service that needs something the project does not own have a third-party note?
4. Does `.likec4/` have an element for every route and endpoint of the notes and a `Flow:` view for every flow diagram, and does `likec4 validate --json .likec4` pass?
5. Does every endpoint of the notes have a `# STUB:` function, and do the models and contracts those functions name exist?
6. Does the board have a task for every endpoint?
7. Which stage markers do the route files carry? `grep -rhoE "^# (STUB|OUTLINED|IMPLEMENTED|REVIEWED):" services/ | sort | uniq -c` counts them.

Tell the user which step you found and why, before starting work on it. If it is one of the steps 5b to 6 and nothing says that the user agreed the step before it, ask for that check first. Services need not be at the same step, so answer per service when they differ.

## Rules that hold in every step

- **Each step feeds the next, not the reverse.** Capabilities come from the descriptions and flows, and endpoints come from capabilities. Do not derive capabilities from route files or pull requests that already exist; use those only to check that nothing was forgotten.
- **Show the user each artifact before deriving the next from it.** The steps are cheap to review on purpose. A changed capability costs one line now and several files after step 7.
- **A change enters at the earliest artifact it affects** and is carried forward from there. For example, a new action on a page is added to the Client API's capability note, then drawn on the wireframe, then the internal service's capability and endpoint, the Client API's endpoint and the callout, the third-party note when the action needs a third party, the LikeC4 model, the stub, the contract and the task follow. Do not restart the workflow for a small change, and do not patch only the last artifact.
- **The web app calls one service, the Client API, whose routes follow the pages and their actions.** Internal services follow their resources. Never copy the internal routes into the Client API.
- **Generated text is regenerated, never edited by hand.** That applies to the callouts of the wireframes, to clients and to frontend types.
- **Record the project's choices in its `AGENTS.md`** in a line or two each: where the service list, the flows, the capability notes and the LikeC4 model are, and the commands that check them.

A project that is not full-stack, such as one service or a command-line tool, does not need this workflow. Use the phases of the base prompt there.
