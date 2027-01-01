---
name: likec4-modeling
description: Author and maintain LikeC4 architecture models — system context, container, component, and dynamic (sequence) views. Invoke when setting up a project's first model, in a full-stack project from its capability notes, when adding/renaming/removing functions, routes, endpoints, database models, pages or services so the corresponding `.likec4/` files stay in sync with the code, or when authoring a new C4 view from scratch.
---

# Authoring & maintaining LikeC4 models

LikeC4 models live under `.likec4/` in the project repo and back the
architecture diagrams referenced by the repo's architecture doc (linked from `AGENTS.md`). They are the source of
truth for the C4 structural/component/sequence views, and they must stay
in sync with the code.

Read the upstream `likec4-dsl` skill for DSL syntax and references; this skill defines our project conventions.

## When to invoke

- Setting up the first model of a project. For a full-stack project, see
  "First model of a full-stack project" below.
- Adding, renaming, or removing a function, endpoint, service, scanner,
  or router that's represented as an `fn` element, or a route, endpoint,
  page or database model of a full-stack project.
- Changing what an endpoint or function calls, reads or writes, because
  that changes a relationship of the model.
- Authoring a new C4 view (context, container, component, sequence).
- Reviewing a PR that touches files referenced by `.likec4/` elements.

Change the model in the same commit or pull request as the code, so
the two never disagree on `main`. After any change, run
`likec4 validate --json .likec4` to verify the model parses.

## C4 view layers

- **Structural** — system context (what exists and what it talks to)
  plus container view (what's inside the system). Establish boundaries
  before designing internals.
- **Component** — break containers into internal components. At the
  lowest level, individual functions are modeled as `fn` elements
  nested inside their parent service/router/scanner. Each element with
  children gets a `view of` for drill-down.
- **Sequence (dynamic)** — one per major user flow, as an
  overview + detail pair. The overview references service-level
  elements for readability; the detail view references `fn`-level
  elements for precision. Detail views use `navigateTo` from the
  overview for drill-down.

## `fn` element naming conventions

Titles must reflect the actual code structure exactly:

- Module-level Python function: `'file_name.function_name()'`
  (e.g. `'media_pipeline.process_new_media()'`)
- Class method: `'file_name.ClassName.method_name()'`
  (e.g. `'rd_scanner.RDScanner._process_added()'`)
- External API endpoint: `'ServicePrefix: HTTP_METHOD /path'`
  (e.g. `'RD: GET /torrents'`)
- Frontend page: descriptive name (e.g. `'Library Page'`)

## Relationship aggregation

Always define relationships at the deepest `fn` level — LikeC4
automatically aggregates them upward through every parent zoom level.
Do NOT duplicate the same relationship at multiple levels.

## View title prefixes (dropdown organization)

Use category prefixes so the views dropdown stays organized:

- `1.` / `2.` / `3.` — hierarchy levels (context → container → component)
- `API:`, `Scanner:`, `Service:`, `DB:`, `Client:`, `Ext:`, `WebDAV:`, …
  — component drill-downs
- `Flow:` — dynamic sequence views

## First model of a full-stack project

In a full-stack project (see the `fullstack-workflow` skill), the model
is set up once the capability notes have their `# Endpoints` sections
and the user has agreed the routes, and before any model, contract or
route file is written. The model is derived from the artifacts that
already exist, so do not invent structure the notes do not have:

| Artifact | Becomes in `.likec4/` |
|---|---|
| Each service of the service list | An `api` element (`webapp` for the web app), in `models/backend/<service>/base.c4` |
| Each `## <Route> Route` of a note's `# Endpoints` section | A `route` element, one file per route: `models/backend/<service>/api/<route>-route.c4` |
| Each `METHOD /path` of that route | An `endpoint` element inside the route |
| Each page or modal the backend for frontend serves | A `page` element inside the web app, in `models/frontend/` |
| Each distinct object label of the CAP lines, such as `#SaveSlot` | A `collection` element inside the owning service's `database`, in `models/database/` |
| Each CAP line | A relationship from the endpoint to the collections the line labels, and one from the consumer to the endpoint when the consumer is a page, a modal or a program without endpoints |
| Each `calls` line under an endpoint | A relationship from that endpoint to the endpoint it calls |
| Each DEP line of the third-party notes | A relationship from the endpoint to an element for the third party |
| Each major user flow | One `dynamic view` with a `Flow:` title, in `views/flows/` |

Keep element kinds in `specs/`, and add one `view of` per service in
`views/backend/` plus one system view.

An endpoint's identifier is the name its route function will have, a
verb and the object such as `create_save_slot`. Choose the name here;
the scaffolding step takes it from the model. Its title is
`'<Route>: METHOD /path'`:

```
model {
    extend Backend.SavesAPI {
        route SavesRoute {
            title 'Saves Route'
            description 'Save slots and their versions.'

            endpoint create_save_slot 'Saves: POST /saves/slots' {
                -> Database.SavesDatabase.SaveSlots 'inserts the slot'
            }
        }
    }
}
```

A relationship starts at the endpoint that makes the call. For
example, the backend for frontend's `create_slot` endpoint points at
`Backend.SavesAPI.SavesRoute.create_save_slot`, not at the Saves API as
a whole.

Propose the list of major flows to the user. Build each view from the
notes: the page, the Client API endpoint behind each action, the
endpoints in its `calls` lines in their order, and what those read or
write. A step without an endpoint means a capability is missing, so add
it to the note first. The diagrams in `docs/user-flows/` are early
ideas. Use them only as a reminder of which flows exist, and follow the
notes where the two differ.

Descriptions are single-quoted, so an apostrophe ends the string early
and the file no longer parses. Write "the slot of the user" or escape
the apostrophe.

Finish with `likec4 validate --json .likec4`, then compare counts:
every endpoint of every `# Endpoints` section has one `endpoint`
element, and every agreed flow has one `Flow:` view. Show the user the
system view and one flow before scaffolding code. Record the model's
location and the validate command in the project's `AGENTS.md`.

From then on, nobody updates the diagrams of `docs/user-flows/`. The
order of a change is: capability note and wireframe, then the model, then models,
contracts and route files. A change that starts in code (a renamed
function, a new helper call, a new collection field that changes what
an endpoint writes) updates the model in the same change.

## Implementation-outline coupling

LikeC4 sequence detail views drive per-component implementation
outlines: the steps a detail view shows for an `fn` element are the
starting steps for that function's outline. Follow the
`implementation-outline` skill for how to write the outline, agree it
with the user, and implement under it.

If an agreed outline ends up differing from the detail view, update the
view so the model and the code stay in sync.
