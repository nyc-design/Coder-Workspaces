---
name: windows-development
description: Use the Windows Development MCP (windev) to build, test, run, and debug native Windows code on the user's desktop, or for Windows shell and file access. Read when a task requires Windows-specific execution or before the first windev tool call.
---

# Windows Development MCP

The `windev` MCP server is MCPProxy running on the user's Windows desktop,
reached over Tailscale. It fronts **Desktop Commander** for terminal, git,
filesystem and process control. Use it instead of asking the user to do Windows
development steps by hand.

## Availability

The server is off by default, so the user enables it per chat. If no
`windev__*` tools appear in your tool list or deferred tool catalog, ask the
user to enable Windows Development for the chat.

If a connection fails, report that the PC, tailnet or MCPProxy may be
unavailable. Do not retry in a loop. A held or unapproved upstream tool is not
available; use approved alternatives instead of trying to bypass approval.

## Calling tools

MCPProxy exposes a small discovery surface, not every upstream tool.

1. Call `windev__retrieve_tools` with a description of what you need.
2. Each result has an exact `name` and a `call_with` value. Invoke the tool
   through the `windev__call_tool_*` variant named by `call_with`, passing that
   exact `name`.
3. When a returned signature is marked lossy (`~`) or is unclear, call
   `windev__describe_tool` for the full schema before invoking it.

Call `windev__retrieve_tools` and `windev__describe_tool` directly. Only names
that `retrieve_tools` returned go through `call_tool_*`; do not guess upstream
tool names.

## Before building

Windows commands operate on the PC's filesystem, not the Linux workspace.

1. Find or clone the repository on Windows and check out the branch under test.
   Push from the workspace first so Windows can fetch it. Preserve local edits.
2. Update submodules and run repository-specific setup as needed.
3. Use native PowerShell and the project's Windows build and test commands.
   Check available toolchains rather than assuming a particular SDK is installed.

Report Windows build/test results separately from Linux validation. Desktop
Commander provides shell and file access, not visual GUI automation; do not
claim visual validation based on a successful launch alone.

## Care on the user's Windows PC

This is the user's personal desktop, not a disposable workspace. Stay inside
the project checkout and its build state. Do not change system settings,
install software, delete files outside the checkout, or access personal
credentials unless explicitly authorized.
