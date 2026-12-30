---
name: user-flow-diagrams
description: Turn the user's page and action descriptions and the service list into simple Mermaid sequence diagrams, one per major user flow, that show which service does what and in which order. Use in the design phase of a full-stack project after the service list exists, when the user asks for user flows, flow diagrams or sequence diagrams of how the services work together, and when a flow or the service list changes.
---

# User flow diagrams

A user flow diagram shows one thing the user does from start to finish, and which services take part. The diagrams settle what each service is responsible for before anyone writes a capability or an endpoint, so keep them simple enough for the user to read in a minute.

## Choose the flows

Read the user's descriptions and the service list (see `service-scaffold`). List the major actions and sequences, such as "start a session", "add a game" or "restore a save", and propose that list to the user before drawing. One flow is one goal of the user. Leave plain reads, such as opening a list page, out of the list unless several services take part.

## Write one file per flow

Write `docs/user-flows/<flow-name>.md` with a heading, one diagram and a few sentences on what the diagram cannot show, such as what happens after a failure:

````markdown
## Arcade Registration

```mermaid
sequenceDiagram
    autonumber
    actor U as Player
    participant C as Client API
    participant A as Arcade API
    participant H as Arcade Agent
    U->>C: Add an Arcade
    C->>A: Request a single-use enrollment code
    A-->>C: Code for the player
    U->>H: Enter code on the host
    H->>A: Enroll with code and machine details
    A-->>H: Arcade ID and credential
    opt Remove Arcade
        C->>A: Revoke the Arcade credential
    end
```

An expired or used code requires a new one. After removal, the agent can no longer claim commands.
````

- The participants are the user, the services of the service list, and outside systems such as a database, a queue or an identity provider. Use the same names as the service list. The web app and the service it calls can be one participant when the web app only passes the action on.
- A message says what is asked or returned in the user's words, such as "Request a single-use enrollment code". Do not write HTTP methods, paths, function names or field names, because those are decided later from the capabilities.
- Show the main path, and at most the one or two branches that change which service is involved, with `opt` or `alt`. Describe other failures in the sentences under the diagram.
- Keep a diagram under about twenty messages. Split a longer flow into two files at the point where the user waits or decides.
- If a step has no obvious owner among the services, ask the user instead of choosing silently, because that answer changes the service list.

## Check and hand over

Render every diagram once, for example with `excalidraw mermaid <file>.mmd --out /tmp/<file>.excalidraw`, because a Mermaid syntax error shows nothing in the editor preview. Then list for the user the flows drawn and the questions the diagrams raised.

The next step is `capability-map`, where every arrow into a service becomes at least one capability of that service. It starts with the Client API, the backend for frontend, and reaches the internal services after the wireframes. When a flow changes later, change the diagram first and then the capabilities that came from the changed arrows. Once the capabilities are grouped into endpoints, each diagram becomes one `Flow:` dynamic view of the LikeC4 model, with the endpoints in place of the plain-language arrows (see `likec4-modeling`). From then on, a changed diagram changes its dynamic view in the same commit.
