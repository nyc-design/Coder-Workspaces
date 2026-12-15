# Example: starting a session

The proposed outline stays at `STUB` while the user reviews the flow.

```python
# STUB: start_session
@router.post("")
async def start_session(body: StartSessionRequest, user_id: UserId) -> SessionDetails:
    """Starts a session using the choices in `body` on an arcade owned by `user_id`."""

    # Find the requested arcade among the user's arcades and return 404 if the user does not own it.

    # Ask `find_online_arcades` whether the agent is online and return 409 if it cannot receive the start command.

    # Select the requested emulator version or its default with `find_release` and return 422 if `find_package` finds no build for the arcade.

    ...
```

The corresponding note groups the first two checks. The line numbers illustrate the link format, not fixed targets.

```markdown
A check approves the proposed logic, not implementation. [Read the outline][start_session].

- [ ] Require an arcade the user owns with an online agent. [find_online_arcades()]
- [ ] Choose a compatible emulator release. [find_release()] · [find_package()]

**Open decision:** Should the saved state's version take precedence over the default?

[start_session]: ../../../../app/api/session_route.py#L48
[find_online_arcades()]: ../../../../app/services/arcade_status.py#L7
[find_release()]: ../../../../app/services/release_lookup.py#L11
[find_package()]: ../../../../app/services/release_lookup.py#L21
```
