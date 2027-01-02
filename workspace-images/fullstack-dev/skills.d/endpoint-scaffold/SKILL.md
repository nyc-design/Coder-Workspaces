---
name: endpoint-scaffold
description: Turn the capability notes into typed stubs in one pass, with an empty class per database model, an empty request and response model per endpoint, and a route file per route whose stub functions answer 501. Then fill in the fields of a service's models and contracts. Use in a full-stack project after the capabilities are grouped into endpoints and the LikeC4 model is set up, when the user asks to scaffold routes, endpoints, models or contracts, when a task says to fill them in, and when an endpoint list changes.
---

# Scaffold models, contracts and route files

The input is each service's capability note with its `# Endpoints` section (see `capability-map`) and the LikeC4 model built from the notes (see `likec4-modeling`).

The notes and the model settle every name and path, so scaffold every service in one pass. Each service's agent designs the fields later.

## Scaffold the empty stubs

### Database models

Write one empty Pydantic class per object label of the CAP lines, such as `SaveSlot` for `#SaveSlot`, in the `app/models/database_models.py` of the service that stores the object, or the project's place for models. The LikeC4 model shows which service that is, because the object's `collection` is in its database. The docstring says in one line what one document stands for.

Settle names that were only proposed now. Change a label in every note that uses it and in the LikeC4 model, in the same commit, then rerun `check_capabilities.py`.

### Contracts

Write one empty request model and one empty response model per endpoint, each with a one-line docstring. Derive the names from the endpoint's identifier in the LikeC4 model: `create_save_slot` gives `CreateSaveSlotRequest` and `CreateSaveSlotResponse`. An endpoint without a request body gets no request model, and one that returns a file, a stream or nothing gets no response model.

Each API has one contracts package with one module per route. Its place depends on who calls the route:

- **Another service of the project calls it**, so a `calls` line in another note names one of its endpoints: `<project>_shared/contracts/<service>_api/<route>_contracts.py`, so both services use one definition.
- **Only an outside program calls it**, such as the web app or an agent on the user's machine: `app/contracts/<route>_contracts.py` inside the service.

Keep the packages' `__init__.py` files empty and import from the route's module, so agents who fill in different services never edit the same file.

### Route files

Create one file per route of the `# Endpoints` section, `app/api/<route>_route.py`, and register its router in `app/main.py`. The module docstring says what the route is for and in which order a caller uses its endpoints.

For each endpoint of the list, write the decorator, the signature typed with its contracts, a docstring and a 501 answer, with one stage marker above the decorator:

```python
# STUB: create_save_slot
@router.post("/slots", status_code=201)
async def create_save_slot(body: CreateSaveSlotRequest) -> CreateSaveSlotResponse:
    """Creates a save slot and returns it with its first version. `body` describes the new slot."""
    raise HTTPException(status_code=501, detail="Not implemented")
```

- The function name and the name in the marker are the endpoint's identifier in the LikeC4 model. The method and path are exactly those of the endpoint list.
- Write no step comments and no helper functions yet. The `implementation-outline` skill adds those per endpoint, and moves the marker from `STUB` to `OUTLINED`, `IMPLEMENTED` and `REVIEWED`.
- Add one test per service that compares the methods and paths of `app.openapi()` with the endpoint list. Do not test for the 501 answer, because a request without the required fields answers 422 once the contracts have fields.

### Check and hand over

1. Run each service's tests and linters.
2. If clients or frontend types are generated from OpenAPI, regenerate them (`openapi-typescript` for the frontend).
3. Run `likec4 validate --json .likec4`, and check that every stub's function name is an `endpoint` identifier of the model and every database model class is a `collection`.
4. Show the user the class names and route files, and have the scaffold merged before any service is handed out. The next step is the board (`endpoint-backlog`).

## Fill in the models and contracts

Two rules let one agent per service work at the same time:

- **A service's agent edits only its own service's contract modules.** When it needs a field from another service, it puts a task for that service on the board (see "Work through a service" in `endpoint-backlog`).
- **Services are filled in from the leaves inward.** The contracts of a service that others call are agreed and in its service branch before those of its callers are written, because a caller's fields depend on them. If two services call each other, agree the fields of those calls with the user first. Database models do not wait for other services.

Show the user the models before the contracts, and the contracts before the first outline.

- **Database models.** Take the fields from what the capabilities read and change. Give every field a type and a short description, and add to the docstring what identifies a document. Above each field, name the functions that write and read it, in exactly this format:

  ```python
  # Written by: create_save_slot, rename_save_slot
  # Read by: list_save_slots
  name: str = Field(description="The name the player sees.")
  ```

  A name is an endpoint's function or a background job. Written means created or changed. Write `none` when nothing does, and ask the user whether the field is needed. Update the lines in the same change as an endpoint that starts or stops using the field.
- **Contracts.** A response returns what the capabilities of its endpoint promise, not the whole database model. Add an endpoint's query parameters to its stub's signature at the same time.
- **Samples.** In the same commit as the models, write one realistic record per database model in the service's `tests/samples.py`, such as `POKEMON_X = Game(...)`, and list the records by collection in `SAMPLES`. An identifier from another service is the one in that service's samples.
- **Sample database.** The shared package has one pytest fixture, `sample_database`, which fills the database `example_<service>` with `SAMPLES`. It empties the database before a test and not after it, so the user can browse the records in DBCode. It starts the MongoDB of the project's `compose.yaml` if none answers on localhost. Each service has a test `test_example_database` that only uses the fixture, so the user can see the records before any endpoint exists.
- **DBCode connection.** Add it once to `dbcode.connections` in `.vscode/settings.json`, with `"driver": "mongodb"`, `"connectionType": "host"`, the host and port, and `"driverOptions": {"protocol": "mongodb://"}`, without which DBCode cannot connect.
- **Pages.** In the backend for frontend, the response of a page's first endpoint holds everything the page shows. Check it against the page's wireframe: every element on the drawing needs a field.

Then regenerate the clients and frontend types.

## Later changes

When an endpoint list changes, change the note first, then the LikeC4 model, then the models, contracts and stubs. Remove the stub and contracts of a removed endpoint in the same change.
