# Workspace guide

Open this file from any editor terminal with `just -g guide`. `just -g` lists the other helper commands.

## Reviewing

- **Comment on code:** select it and press Cmd+Shift+W (Ctrl+Alt+W). Then run "Code Feedback: Copy Open Notes" and paste the notes into the chat.
- **Approve a logic outline:** say so in the chat. Say "reviewed" once you have checked the finished code.
- **Open an agent's branch:** run "Worktrees: Open Worktree...". Agents work in `/workspaces/worktrees/<branch>/<repo>`.
- **Play a code tour:** pull the branch, then run "V-NOC: Open Tour…".

## Backlog board

- **Open it:** use File > Add Folder to Workspace with `/workspaces/worktrees/backlog/<repo>`, then run "Backlog: Open Kanban Board". For the web board, ask an agent for the link once and bookmark it. The board starts with the workspace.
- **Finish a task:** tell the agent when you have merged its pull request, so that it moves the task to Done.

## Git shortcuts

The Windows and Linux keys are in brackets. The first two need the Source Control panel open.

- **Commit everything and sync:** Cmd+Shift+Enter (Ctrl+Shift+Enter)
- **Only write the commit message:** Cmd+Alt+Enter (Ctrl+Alt+Enter)
- **Push:** Ctrl+Cmd+P (Ctrl+Alt+P)
- **Pull:** Ctrl+Cmd+L (Ctrl+Alt+U)
- **Sync:** Ctrl+Cmd+S (Ctrl+Alt+X)

## Good to know

- **Get the latest skills:** run `just -g update-skills`, then tell a running chat to read the skill again. A restart also updates them.
- **New or changed secrets:** run `just -g refresh-secrets`, then open a new terminal.
- **Excalidraw's Library panel** is shared by all workspaces, so a change there shows up everywhere.
- **Mac or Windows work:** switch on the Mac or Windows Development MCP in the chat, and keep that computer awake.
