---
name: endpoint-scaffold
description: Turn the endpoint lists of the capability notes into code that can be reviewed but does nothing yet. The database models come first, then the request and response contracts, then one route file per route with a stub function per endpoint that answers 501. Use in a full-stack project after the capabilities are grouped into endpoints and the LikeC4 model is set up, when the user asks to scaffold routes, endpoints, models or contracts, and when an endpoint list changes.
---

# Scaffold models, contracts and route files

The input is each service's capability note with its `# Endpoints` section (see `capability-map`) and the LikeC4 model built from the notes (see `likec4-modeling`). If `.likec4/` has no element for the service's routes and endpoints yet, do that step first. The output is every route file, with one stub per endpoint, and the models and contracts those stubs name. Nothing is implemented in this step, so the user can review names, fields and shapes cheaply.

Work on one service at a time and in this order, because each part names the part before it. Show the user the models before the contracts, and the contracts before the route files.

## 1. Database models

The object labels of the CAP lines, such as `#SaveSlot`, are the model class names. List the distinct labels of the service's note; each is one model, unless the user agrees that two labels are one object.

- Write the models as Pydantic classes in `app/models/database_models.py`, or the project's place for them. A service owns the models it stores; a label that belongs to another service's data is not a model here.
- Take the fields from what the capabilities read and change. Give every field a type and a short description, and write in the class docstring what one document stands for and what identifies it.
- When a label was a proposed name, settle the name now and change the label in every note that uses it, then rerun `check_capabilities.py`.
- Every model has a `collection` element in the LikeC4 model, and the reverse. When you settle or change a name here, or find a model the LikeC4 model lacks, change the LikeC4 model in the same commit.

## 2. Contracts

Write one request model and one response model per endpoint, named after the endpoint's function, such as `CreateSaveSlotRequest` and `SaveSlotSummary`. A response returns what the capabilities of that endpoint promise, not the whole database model.

- Contracts of a route that another service of the project calls go in the shared package, such as `<project>_shared/contracts/<service>_contracts.py`, so the caller and the service use one definition. Contracts of a route only an outside program calls stay in the service.
- For the backend for frontend, the response of a page's first endpoint holds everything the page shows. Check the response against the page's wireframe: every element on the drawing needs a field.

## 3. Route files and endpoint stubs

Create one file per route of the `# Endpoints` section, `app/api/<route>_route.py`, and register its router in `app/main.py`. The module docstring says what the route is for and in which order a caller uses its endpoints.

For each endpoint of the list, write the decorator, the signature with its contracts, a docstring and a 501 answer, with one stage marker above the decorator:

```python
# STUB: create_save_slot
@router.post("/slots", status_code=201)
async def create_save_slot(
    body: CreateSaveSlotRequest, user_id: WriteUserId
) -> SaveSlotSummary:
    """Creates a slot for `user_id` and returns it with its first version. `body` names the game and the slot's name."""
    raise HTTPException(status_code=501, detail="Not implemented")
```

- The function name is the identifier of the endpoint's element in the LikeC4 model, a verb and the object, and the same name appears in the stage marker. The method and path are exactly those of the endpoint list.
- Write no step comments and no helper functions yet. The `implementation-outline` skill adds those per endpoint, and moves the marker from `STUB` to `OUTLINED`, `IMPLEMENTED` and `REVIEWED`.
- Add one test per route that asserts every endpoint is registered and answers 501, so a missing or misspelled path fails.

## 4. Check and hand over

1. Run the service's tests and linters.
2. Compare the routes of the running app with the note. Every `METHOD /path` of the `# Endpoints` section must exist in the app's OpenAPI document, and the app must have no other path except the health check.
3. If clients or frontend types are generated from OpenAPI, regenerate them (`openapi-typescript` for the frontend).
4. Run `likec4 validate --json .likec4`, and check that every stub's function name is an `endpoint` identifier of the model and every model class is a `collection`.

When an endpoint list changes later, change the note first, then the LikeC4 model, then the models, contracts and stubs in the same order. Remove the stub of a removed endpoint in the same change. The next step is one task per endpoint on the board (`endpoint-backlog`).
