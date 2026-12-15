# Example: starting a session

This excerpt stays at `STUB` while the user reviews the flow.

```python
# STUB: start_session
@router.post("")
async def start_session(body: StartSessionRequest, user_id: UserId) -> SessionDetails:
    """Starts a session using the choices in `body` on an arcade owned by `user_id`."""

    # Query the database for the arcade matching `body.arcade_id` and `user_id`, and return 404 if none matches.

    # Ask `find_online_arcades` whether the agent subscribes to the arcade's Redis channel and return 409 if not, or 503 if Redis is unavailable.

    # Call the Library API with `get_games` for `user_id` and `body.game_ids`, return 404 for missing games and 422 for mixed platforms, and use the shared platform for the session.

    # Load the emulator by `body.emulator_id` from the database, return 404 if missing and 422 if disabled or `find_platform_support` finds no support for the session platform.

    ...
```

The purpose covers the whole request. The checklist excerpt shows why the Library call precedes the emulator check. Resolve the example links against the actual definitions.

```markdown
**Purpose:** When a player presses Play, we check that their chosen arcade is online and that the emulator can use their games, save slot and settings. We reserve the save slot so another session can’t use it at the same time. We then queue the startup tasks and notify the Arcade Agent to fetch them. The player sees “starting” while the agent gets the game ready.

A check approves the proposed logic, not implementation. [Read the outline][start_session].

- [ ] Load the arcade from the database by `body.arcade_id` and `user_id`, then check its Redis channel for a subscriber. [find_online_arcades()]
- [ ] Fetch the user's games from the Library API by `body.game_ids` and use their shared platform for the session. [get_games()]
- [ ] Load the emulator from the database by `body.emulator_id`. If enabled, find its `PlatformSupport` entry for the games' platform. [find_platform_support()]

[start_session]: ../../../../app/api/session_route.py#L48
[find_online_arcades()]: ../../../../app/services/arcade_status.py#L7
[get_games()]: ../../../../app/services/library_client.py#L22
[find_platform_support()]: ../../../../app/services/emulator_support.py#L9
```
