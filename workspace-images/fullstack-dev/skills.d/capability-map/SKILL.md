---
name: capability-map
description: List what each consumer needs from each service as CAP lines, draw mobile wireframes of the web app's pages and modals with those lines as callouts, then group the lines into routes and endpoints. Use in the design phase of a full-stack project, after the user flows exist and before route files are scaffolded, and when the user asks for capabilities, CAP lines, a task note per service, wireframes linked to capabilities, or for endpoints to be grouped or regrouped.
---

# Capability map

A capability is one thing a consumer needs from a service, written as one line. The capabilities come first, and the endpoints are derived from them by grouping. Do not start from route files or a pull request that already exists, because the capability list is meant to correct those and not to repeat them.

Work in this order, and show the user each result before the next step:

1. Write the capabilities of every service, per consumer.
2. Draw the wireframes of the web app's pages and modals from the capabilities of the service the web app calls.
3. Group the capabilities into routes and endpoints.
4. Regenerate the wireframes, so their callouts show the endpoints.

## One capability note per service

Each service has one note, attached to the service's folder as a V-NOC note: `vnoc doc new --no-marker --title <service>-capabilities <service folder>`. If the project already uses another name for these notes, keep that name.

A consumer is whoever asks the service for something. For an internal service, the consumers are the services and programs that call it, such as `Client API` or `Arcade Agent`. For the service the web app calls, which is a backend for frontend, the consumers are the app's pages and modals, such as `Library Page` or `Save Slot Modal`.

Derive the capabilities from the user's page and action descriptions and from the sequence diagrams in `docs/user-flows/`. Every arrow into a service in a diagram is at least one capability of that service, with the arrow's sender as the consumer. A capability of the backend for frontend that needs another service ends with "through <Service>", and that service's note then needs a capability with the backend for frontend as consumer.

Write the note with one `## <consumer>` heading per consumer. Until the capabilities are grouped, each line has `#unmapped` where the endpoint will go:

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

The wireframes show the user where each capability appears in the app, so that a missing or misplaced capability is visible. Draw mobile screens unless the user asks for desktop.

Copy `wireframe_kit.py` and `example_pages.py` from this skill's folder into the project's `.excalidraw/` folder, and rename the second to `pages.py`. In `pages.py`, set the note's path, the output folder and the app's bottom tabs in `setup`, then write one function per page or modal of the note. The docstrings in `wireframe_kit.py` describe the widgets. Ask the user for the app's tabs if no document names them; do not take them from an old drawing.

- A callout names its capabilities by part of their text, such as `Calls("list and search games")`, or by endpoint once they have one, such as `Calls("DELETE /library/{game_id}")`. Never number capabilities, because numbers change whenever a line is added, removed or moved.
- Run `python3 .excalidraw/pages.py` to write the drawings. The kit reads the capability text from the note, so the drawings are regenerated after the note changes and are never edited by hand. `python3 .excalidraw/pages.py --check` reports drawings that no longer match the note.
- The kit stops with a message when a capability of a page is on no screen, when a callout matches no capability, and when the note has a page without a drawing. Fix the pages file or the note; do not remove the capability to make the message go away.
- Under each page's heading in the note, add a link to its drawing: `Wireframe: [library-page.excalidraw](<relative path>)`. The drawing's callouts link back to the note.
- Look at every drawing before showing it. Render it with `excalidraw render <file>.excalidraw --out <file>.png`, serve the folder with `python3 -m http.server`, and take a screenshot of the PNG with the Playwright MCP. Then run `excalidraw check <file>.excalidraw` on each drawing, one file per command.
- If the user has commented on or edited the drawings, read their changes and carry them into the note or the pages file before regenerating, because regenerating overwrites the drawings.

## Group capabilities into routes and endpoints

Group one service at a time, and propose the grouping to the user before writing it into every line.

- **An internal service follows its resources.** A route is one resource or a small family of resources, such as a Saves Route for save slots and their versions. Capabilities that read or change the same object in the same way share an endpoint, whichever consumer asks.
- **The backend for frontend follows the pages.** A route is one page or modal. The route's first endpoint returns everything the page shows when it opens, and each other endpoint is one action the user takes on that page. Do not copy the internal services' routes into the backend for frontend.
- Keep two capabilities in separate endpoints when they have different effects, different permissions or different callers that must not see each other's data. Merge them when one request with one response serves both.
- Several capabilities may share one endpoint, and one capability may need several endpoints, in which case the line carries several endpoint labels.

Then write the result into the note. Put the lines under `### <Route> Route` headings inside each consumer, replace `#unmapped` with `#<Route>: <METHOD /path>`, and add an endpoint list at the end of the note:

```markdown
# Endpoints

## Library Page Route
- [ ] GET /library
- [ ] DELETE /library/{game_id}
```

Run `python3 <this skill's folder>/check_capabilities.py <notes>`. It reports a line TodoForge cannot parse, an endpoint label the list does not have, and a listed endpoint no capability uses. Regenerate the wireframes afterwards, and change text callouts to endpoint callouts where that reads better.

## Keep it current

When a capability or endpoint changes later, change the note first, then rerun `check_capabilities.py` and the wireframes, and only then the route files and tasks that follow from the note (see `endpoint-scaffold` and `endpoint-backlog`). Record the format and the generator command in the project's `AGENTS.md` in one or two lines.
