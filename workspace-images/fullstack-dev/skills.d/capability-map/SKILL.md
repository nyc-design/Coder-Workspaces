---
name: capability-map
description: List what the web app needs from the Client API as CAP lines, group those into pages, modals and navigation, draw wireframes with the lines as callouts, list what the internal services must provide, derive the routes and endpoints of the services and then of the Client API, and map third-party APIs and runtime dependencies as DEP lines. Use in the design phase of a full-stack project, after the user flows exist and before route files are scaffolded, and when the user asks for capabilities, CAP lines, a task note per service, wireframes linked to capabilities, third parties or dependencies of a service, or for endpoints to be grouped or regrouped.
---

# Capability map

A capability is one thing a consumer needs from a service, written as one line. Endpoints are derived from capabilities by grouping.

The Client API is the backend for frontend, the one service the web app calls. Its name may differ. Every other service is internal.

Work in this order:

1. **Client API capabilities.** Write what the app needs from the Client API, without deciding on which page.
2. **Pages and modals.** Group those capabilities into pages and modals.
3. **Tabs and navigation.** Group the pages into tabs, and say from where each page and modal opens.
4. **Wireframes.** Draw each page and modal, with its capabilities as callouts.
5. **Internal service capabilities.** Write what each internal service must provide for those capabilities and for other callers.
6. **Internal service endpoints.** Group those capabilities into routes and endpoints.
7. **Client API endpoints.** Group the Client API's capabilities too, and list which internal endpoints each endpoint calls.
8. **Endpoints on the wireframes.** Refresh the callouts, so each one shows its Client API endpoint.
9. **Third parties.** Map the third-party APIs and runtime dependencies of each endpoint.

**The user checks every step before the next one starts.** Show the result with your open questions and proposals, and end your turn without preparing a later step. Go on only when the user has said that the step is right. An answer to a question or a request for a change is not yet that agreement, so make the change and show the result again. When a step shows that an earlier one was wrong, correct the earlier result first and show that too.

## One capability note per service

Each service has one note, attached to the service's folder as a V-NOC note: `vnoc doc new --no-marker --title <service>-capabilities <service folder>`. Keep the project's own name for these notes if it has one. If the command answers "no file", follow step 6 of the scaffold in `service-scaffold`, because V-NOC sees no code in the folder.

A consumer is whoever asks the service for something, and has one `## <consumer>` heading in the note. The consumers of an internal service are the services and programs that call it, such as `Client API` or `Arcade Agent`. The consumers of the Client API are the app's pages and modals, such as `Library Page` or `Save Slot Modal`, and until step 2 the one consumer `Web App`.

### Client API (steps 1 to 3)

**Step 1.** List everything the user can see or do, from the user's descriptions and the diagrams in `docs/user-flows/`. Put every line under `## Web App`, also when a description already names a page. End a line with "through <Service>" when a diagram shows which internal service it needs. `#unmapped` stands where the endpoint will go:

```markdown
## Web App

- CAP(Web App, #unmapped, #LibraryItem): List and search games in the library through Games API
- CAP(Web App, #unmapped, #SaveSlot): Rename a save slot through Saves API
```

**Step 2.** Propose the pages and modals. Then move each line under the heading of its page or modal, and make that the line's consumer. A capability that two pages need gets a line under each.

**Step 3.** Propose the tabs, and add them at the top of the note. Every page and modal appears under the tab, page or modal that opens it:

```markdown
# Navigation

- Library (tab)
  - Library Page
    - Save Slot Modal
- Sign-in Page (before the tabs)
```

### Internal services (step 5)

Add "through <Service>" to every other Client API capability that needs an internal service, and rerun `cap_callouts.py`. Each capability with "through <Service>" needs at least one capability in that service's note. Then add what other callers need: every arrow into a service in a diagram is at least one capability, with the arrow's sender as the consumer. Ask the user when no service clearly owns a capability.

Then redraw the diagrams in `docs/user-flows/` from the notes, and show them with this step, so the user sees how the capabilities are divided between the services. Every message to a service is one of its capabilities, in a few words of the line's text.

## The CAP line

```
- CAP(<consumer>, #<Route>: <METHOD /path>, #<DatabaseModel>, …): <text>
```

TodoForge lists these lines, and the user filters them by consumer (`owner:"Client API"`), route (`Saves:`), endpoint (`label:"Saves: POST /slots"`) and object (`#SaveSlot`).

- **A line has at most one endpoint label.** Split a capability that needs two endpoints into one line per endpoint, each saying what that endpoint does for the consumer. Several lines may name the same endpoint.
- The object labels are the database models the capability reads or changes, written as the model's class name, such as `#SaveSlot`. Before the models exist, choose the name the class will have and tell the user that the name is a proposal.
- Some capabilities stay `#unmapped` for good, such as a login that an identity provider handles.
- Use no checkbox before `CAP`, no parentheses inside the metadata, at most 200 characters of metadata, and no `@word` in the text. Each of these breaks TodoForge's parsing.
- Write the text as what the consumer gets, starting with a verb, and not as an implementation step.

## Wireframes

You design every screen yourself. Draw mobile screens unless the user asks for desktop, and show the agreed tabs in the navigation bar.

Draw one `.excalidraw` file per page or modal, in `.excalidraw/mobile/` or `.excalidraw/desktop/`, with one device frame per state of the page that matters, such as the list and the list in selection mode.

- **Use the shared library for frames and components** (see the `excalidraw-library` skill).
- **Draw the rest as element skeletons** (rectangles with a label, text, arrows) with `excalidraw render <skeletons>.json --out <drawing>.excalidraw`. Do this before placing library items, because `excalidraw render` writes a whole file.
- **Add one callout beside each element that serves a capability.** A callout is a text element whose only line is `CAP: <key>`, placed outside the device frame, with an arrow to the element. The key is one of:
  - an endpoint, `CAP: GET /library`, for every capability of the page with that endpoint;
  - an endpoint and part of the text, `CAP: GET /save-slots/{slot_id} | versions`, when several elements share one endpoint;
  - part of a capability's text, `CAP: rename a save slot`, which also works before endpoints exist;
  - `CAP: unmapped`, for every capability of the page without an endpoint.
- **Link the drawing from the note.** Under the page's `## <consumer>` heading, add the line `Wireframe: [library-page.excalidraw](<path relative to the note>)`.

Then run `python3 <this skill's folder>/cap_callouts.py <note>`, and again after every change to the note. It writes the matching CAP lines under each callout's key and leaves the rest of the drawing as it is. It also reports capabilities, callouts and pages that do not match. Never remove a capability to make a message go away. `--check` reports without writing.

Never type a capability's text into a drawing and never number capabilities, because both go out of date.

Look at every drawing before showing it. Render it with `excalidraw render <file>.excalidraw --out <file>.png`, serve the folder with `python3 -m http.server`, and take a screenshot of the PNG with the Playwright MCP. Then run `excalidraw check <file>.excalidraw` on each drawing, one file per command.

### Comments from the user

The user comments on a drawing with a text box that starts with `COMMENT:`, beside the thing it is about. `cap_callouts.py` prints every comment, so run it and read its output before you change a drawing or the note.

Change a missing or wrong capability in the note, and a layout problem in the drawing. Then delete the comment's text box, and tell the user what you changed for each comment. When you have a question about a comment, leave it in place and ask.

## Group capabilities into routes and endpoints

Take one service at a time, and propose its grouping to the user before writing it into every line.

- **An internal service follows its resources.** A route is one resource or a small family of resources, such as a Saves Route for save slots and their versions. Capabilities that read or change the same object in the same way share an endpoint, whichever consumer asks.
- **The Client API follows the pages.** A route is one page or modal. Its first endpoint returns everything the page shows when it opens, and each other endpoint is one action the user takes there. Do not copy the internal services' routes.
- **Work out each Client API endpoint from the internal endpoints it calls**, and list those under it in the order of the calls. If one it needs is missing, correct the internal service first.
- Keep two capabilities in separate endpoints when they have different effects, different permissions or different callers that must not see each other's data. Merge them when one request with one response serves both.

Then write the result into the note. Put the lines under `### <Route> Route` headings inside each consumer, replace `#unmapped` with `#<Route>: <METHOD /path>`, and add an endpoint list at the end of the note:

```markdown
# Endpoints

## Save Slot Modal Route
- [ ] GET /save-slots/{slot_id}
  - calls Saves API, Saves: GET /slots/{slot_id}
  - calls Games API, Games: GET /games/{game_id}
- [ ] PATCH /save-slots/{slot_id}
  - calls Saves API, Saves: PATCH /slots/{slot_id}
```

Every Client API endpoint has its `calls` lines, or the line `- calls nothing`. An internal endpoint has them only when it calls another service's endpoint.

Run `python3 <this skill's folder>/check_capabilities.py <all notes>`. It reports lines TodoForge cannot parse, lines with several endpoint labels, endpoints that do not match between lines and lists, and missing or unknown calls.

In step 8, rerun `cap_callouts.py`, and change a callout's text key to an endpoint key where that reads better.

## Third-party APIs and runtime dependencies

A third party is anything the service needs at run time that the project does not own: a web service someone else runs, data the project downloads, or a package or program that runs inside the service. Write them in a second note on the service's folder, titled "<Service> third-party services and dependencies". The note has one `## <third party>` heading per third party with a sentence on what it is, and under it one line per endpoint that uses it.

```markdown
- DEP(<third party>, #<Route>: <METHOD /path>, #<DatabaseModel>, …, #<kind>): <what the third party does for this endpoint>
```

- The third party is the owner, so the user filters with `owner:"IGDB"`. The endpoint label is written exactly as in the CAP lines, and the endpoint must be in the `# Endpoints` section of the service's capability note.
- The object labels are the database models the third party's answer fills or changes.
- The last label is the kind: `#public-api` for a web service someone else runs, `#dataset` for data the project downloads and keeps, and `#library` for a package or program that runs inside the service, such as rclone or FFmpeg.
- The parsing rules of CAP lines apply. An endpoint that only reads what an earlier call stored gets no line.

Say in the note which choices are proposals, and what has not been checked, such as rate limits and terms of use.

## Keep it current

The notes, wireframes and LikeC4 model stay correct after the design is finished. When work on a service or page changes a capability, an endpoint or what it calls, a third party, or a screen element that serves a capability, update them in the same pull request as the code. Styling does not count, and an internal code change affects only the model.

Change the notes and drawings first, in the order of the steps, and rerun both scripts. Then change what follows from them, in this order: the DEP lines, the LikeC4 model (`likec4-modeling`), the route files (`endpoint-scaffold`) and the tasks (`endpoint-backlog`). If the code came first, correct the rest to match it and tell the user what changed. Record the CAP format and the two check commands in the project's `AGENTS.md`.

After step 9, set up the LikeC4 model (see "First model of a full-stack project" in `likec4-modeling`).
