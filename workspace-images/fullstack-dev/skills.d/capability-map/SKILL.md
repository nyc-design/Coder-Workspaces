---
name: capability-map
description: List what each page needs from the Client API as CAP lines, draw wireframes with those lines as callouts, list what the internal services must provide, group the services' lines into routes and endpoints, then the Client API's, show those endpoints on the wireframes, and map third-party APIs and runtime dependencies as DEP lines. The user checks each step before the next one starts. Use in the design phase of a full-stack project, after the user flows exist and before route files are scaffolded, and when the user asks for capabilities, CAP lines, a task note per service, wireframes linked to capabilities, third parties or dependencies of a service, or for endpoints to be grouped or regrouped.
---

# Capability map

A capability is one thing a consumer needs from a service, written as one line. The capabilities come first, and the endpoints are derived from them by grouping. Do not start from route files or a pull request that already exists, because the capability list is meant to correct those and not to repeat them.

The Client API is the service the web app calls, which is a backend for frontend. A project may use another name for it. Every other service is an internal service.

Work in this order. It starts at what the user sees, goes down to the internal services, and comes back up to the screens:

1. **Client API capabilities.** Write what each page and modal needs from the Client API.
2. **Wireframes.** Draw each page and modal, with its capabilities as callouts.
3. **Internal service capabilities.** Work out which services each Client API capability needs, and write what each of those services must provide.
4. **Internal service endpoints.** Group each internal service's capabilities into routes and endpoints.
5. **Client API endpoints.** Work back from the internal endpoints to the Client API's routes and endpoints.
6. **Endpoints on the wireframes.** Refresh the callouts, so each one shows its Client API endpoint.
7. **Third parties.** Map the third-party APIs and runtime dependencies of each endpoint.

**The user checks every step before the next one starts.** At the end of a step, show the user the result, list your open questions and proposals, and end your turn. Start the next step only when the user has said that this one is right. An answer to one question, or a request for a change, is not yet that agreement: make the change and show the result again. Do not prepare a later step in the meantime, because a correction would undo it.

When a step shows that an earlier one was wrong, such as a drawing that needs a capability nobody wrote down, correct the earlier result first and show the user that correction too.

## One capability note per service

Each service has one note, attached to the service's folder as a V-NOC note: `vnoc doc new --no-marker --title <service>-capabilities <service folder>`. If the project already uses another name for these notes, keep that name.

A consumer is whoever asks the service for something. For an internal service, the consumers are the services and programs that call it, such as `Client API` or `Arcade Agent`. For the Client API, the consumers are the app's pages and modals, such as `Library Page` or `Save Slot Modal`.

**The Client API's note comes first (step 1).** Derive its capabilities from the user's page and action descriptions, and from the arrows into the Client API in the sequence diagrams in `docs/user-flows/`. Go through the app page by page. End a capability with "through <Service>" when a diagram already shows which internal service it needs, and leave that out when no diagram does. Do not write the notes of the internal services yet.

**The internal services' notes follow the wireframes (step 3).** Go through the Client API's capabilities one by one, and add "through <Service>" to each one that needs an internal service and does not say so yet. Each of them needs at least one capability in that service's note, with the Client API as consumer. Then add what other callers need, such as another internal service or a desktop agent, from the remaining arrows in the diagrams. Every arrow into a service is at least one capability of that service, with the arrow's sender as the consumer. Ask the user when no service clearly owns a capability. Run `cap_callouts.py` again afterwards, because the callouts repeat the lines you changed.

Write each note with one `## <consumer>` heading per consumer. Until the capabilities are grouped, each line has `#unmapped` where the endpoint will go:

```markdown
## Library Page

- CAP(Library Page, #unmapped, #LibraryItem): List and search games in the library through Games API
- CAP(Library Page, #unmapped, #LibraryItem): Delete selected games from the library through Games API
```

## The CAP line

```
- CAP(<consumer>, #<Route>: <METHOD /path>, #<DatabaseModel>, …): <text>
```

TodoForge lists these lines in the editor. It reads the consumer as the owner and the first label as the subtag, so the user can filter by consumer (`owner:"Client API"`), by route (`Saves:`), by endpoint (`label:"Saves: POST /slots"`) and by object (`#SaveSlot`).

- The object labels are the database models the capability reads or changes, written as the model's class name, such as `#SaveSlot`. Before the models exist, choose the name the class will have and tell the user that the name is a proposal.
- A capability without an endpoint has `#unmapped` in the endpoint's place. Some stay unmapped for good, such as a login that an identity provider handles.
- Use no checkbox before `CAP`, no parentheses inside the metadata, at most 200 characters of metadata, and no `@word` in the text. Each of these breaks TodoForge's parsing.
- Write the text as what the consumer gets, starting with a verb, and not as an implementation step.

## Wireframes

Draw the wireframes in step 2, from the Client API's note. They show the user where each capability appears in the app, so that a missing or misplaced capability is visible. You design every screen yourself, from the user's descriptions and the page's capabilities; no tool lays a page out for you. Draw mobile screens unless the user asks for desktop, and ask the user for the app's navigation tabs if no document names them.

Draw one `.excalidraw` file per page or modal, in `.excalidraw/mobile/` or `.excalidraw/desktop/`, with one device frame per state of the page that matters, such as the list and the list in selection mode.

- **Use the shared library for frames and components.** Read the `excalidraw-library` skill, which gives the commands to find an item, look at it and place it in a drawing. The library has device and desktop frames, form controls, lists, charts, dashboard charts, maps, media players and icons, and the user sees the same library in the editor.
- **Draw the rest as element skeletons** (rectangles with a label, text, arrows) with `excalidraw render <skeletons>.json --out <drawing>.excalidraw`, as the base prompt describes. Write the skeletons first and place library items into the resulting file afterwards, because `excalidraw render` writes a whole file.
- **Add one callout beside each element that serves a capability.** A callout is a text element whose only line is `CAP: <key>`, placed outside the device frame, with an arrow to the element. The key is one of:
  - an endpoint, `CAP: GET /library`, for every capability of the page with that endpoint;
  - an endpoint and part of the text, `CAP: GET /save-slots/{slot_id} | versions`, when several elements share one endpoint;
  - part of a capability's text, `CAP: rename a save slot`, which also works before endpoints exist;
  - `CAP: unmapped`, for every capability of the page without an endpoint.
- **Link the drawing from the note.** Under the page's `## <consumer>` heading, add the line `Wireframe: [library-page.excalidraw](<path relative to the note>)`.

Then run `python3 <this skill's folder>/cap_callouts.py <note>`. It writes the matching CAP lines of the note under each callout's key and links the callout to the note. It reports a capability of a page that no callout shows, a callout that matches nothing, and a page without a drawing. Fix the drawing or the note; do not remove a capability to make a message go away.

Never type a capability's text into a drawing and never number capabilities, because both go out of date when a line is added, removed or moved. After the note changes, run `cap_callouts.py` again. It changes only the callouts, so what you or the user drew or commented in the editor stays. `--check` reports out-of-date callouts without writing.

Look at every drawing before showing it. Render it with `excalidraw render <file>.excalidraw --out <file>.png`, serve the folder with `python3 -m http.server`, and take a screenshot of the PNG with the Playwright MCP. Then run `excalidraw check <file>.excalidraw` on each drawing, one file per command.

### Comments from the user

The user reviews a drawing in the Excalidraw editor and leaves a comment as a text box beside the thing it is about, with `COMMENT:` as its first word. `cap_callouts.py` prints every comment of every drawing each time it runs, so run it and read its output before you change a drawing or the note.

Handle a comment where it belongs: a missing or wrong capability is changed in the note, and a layout problem is changed in the drawing. Then delete the comment's text box, and tell the user what you changed for each comment. Leave a comment in place when you have a question about it, and ask the question.

## Group capabilities into routes and endpoints

Group the internal services first (step 4) and the Client API after them (step 5). Take one service at a time, and propose its grouping to the user before writing it into every line.

- **An internal service follows its resources.** A route is one resource or a small family of resources, such as a Saves Route for save slots and their versions. Capabilities that read or change the same object in the same way share an endpoint, whichever consumer asks.
- **The Client API follows the pages, and is worked out from the internal endpoints.** For each Client API capability, name the internal endpoints that serve it. If there is none and the Client API cannot serve it alone, a capability or an endpoint is missing in an internal service, so correct that service first. Then group the capabilities by page. A route is one page or modal. The route's first endpoint returns everything the page shows when it opens, and each other endpoint is one action the user takes on that page. Show the user which internal endpoints each Client API endpoint calls. Do not copy the internal services' routes into the Client API.
- Keep two capabilities in separate endpoints when they have different effects, different permissions or different callers that must not see each other's data. Merge them when one request with one response serves both.
- Several capabilities may share one endpoint, and one capability may need several endpoints, in which case the line carries several endpoint labels.

Then write the result into the note. Put the lines under `### <Route> Route` headings inside each consumer, replace `#unmapped` with `#<Route>: <METHOD /path>`, and add an endpoint list at the end of the note:

```markdown
# Endpoints

## Library Page Route
- [ ] GET /library
- [ ] DELETE /library/{game_id}
```

Run `python3 <this skill's folder>/check_capabilities.py <notes>`. It reports a line TodoForge cannot parse, an endpoint label the list does not have, and a listed endpoint no capability uses.

Once the user has agreed the Client API's endpoints, put them on the wireframes (step 6). Run `cap_callouts.py` again, so the callouts show the endpoints, and change a text key to an endpoint key where that reads better. Then show the user the drawings again.

## Third-party APIs and runtime dependencies

A third party is anything the service needs at run time that the project does not own: a web service someone else runs, data the project downloads, or a package or program that runs inside the service. Map them last (step 7), because each line names an endpoint. During the earlier steps, note a third party you notice as a candidate under its heading, and add its lines once the endpoints exist.

When an endpoint needs a third party, write that down in a second note on the service's folder, titled "<Service> third-party services and dependencies". The note has one `## <third party>` heading per third party with a sentence on what it is, and under it one line per endpoint that uses it:

```markdown
- DEP(<third party>, #<Route>: <METHOD /path>, #<DatabaseModel>, …, #<kind>): <what the third party does for this endpoint>
```

- The third party is the owner, so the user filters with `owner:"IGDB"`. The endpoint label is written exactly as in the CAP lines, and the endpoint must be in the `# Endpoints` section of the service's capability note.
- The object labels are the database models the third party's answer fills or changes.
- The last label is the kind: `#public-api` for a web service someone else runs, `#dataset` for data the project downloads and keeps, and `#library` for a package or program that runs inside the service, such as rclone or FFmpeg.
- The parsing rules of CAP lines apply. An endpoint that only reads what an earlier call stored gets no line.

Say in the note which choices are proposals, and what has not been checked, such as rate limits and terms of use.

## Keep it current

When a capability or endpoint changes later, change the notes first, in the order of the steps above, then rerun `check_capabilities.py` and `cap_callouts.py`, and redraw the screens the change affects. Only then change what follows from the note, in this order: the DEP lines of the third-party note, the LikeC4 model (`likec4-modeling`), the route files (`endpoint-scaffold`) and the tasks (`endpoint-backlog`). Record the CAP format and the two check commands in the project's `AGENTS.md` in one or two lines.

Once the user has agreed the routes, endpoints and third parties of every service, the next step is setting up the LikeC4 model from the notes and the flow diagrams (see "First model of a full-stack project" in `likec4-modeling`).
