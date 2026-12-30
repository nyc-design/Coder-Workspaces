## Services

- **Scaffold a backend service:** `just -g scaffold-service saves_api "Owns the save files"` creates `services/backend/saves_api`, or completes that folder if it exists.

## Wireframes and capabilities

- **Comment on a wireframe:** add a text box that starts with `COMMENT:` beside the thing it is about.
- **Capability steps:** the agent stops after each one. Tell it the step is right, and it starts the next.
- **Change a capability:** edit its `CAP(...)` line in the note, not the callout in the drawing. Callouts are rewritten from the note.
- **Filter capabilities in TodoForge:** use `owner:"Library Page"` for a page, `Saves:` for a route, or `#SaveSlot` for a database model.
- **Filter third parties in TodoForge:** `DEP(...)` lines work the same way: `owner:"IGDB"` for a third party, and `#public-api`, `#dataset` or `#library` for the kind.
