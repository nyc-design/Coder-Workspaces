---
name: mac-development
description: Use the Mac Development MCP (macdev) to build, test, run, and debug Apple-platform code on the user's MacBook - Xcode builds and tests, simulators, physical devices, UI automation, and Mac shell or file access. Read when a task needs Xcode, an Apple SDK, a simulator, a device, or signing, or before the first macdev tool call.
---

# Mac Development MCP

The `macdev` MCP server is MCPProxy running on the user's MacBook Pro, reached
over Tailscale. It fronts two servers:

- **XcodeBuildMCP**: structured Xcode builds and tests, simulators, physical
  devices, debugging, and UI automation.
- **Desktop Commander**: terminal, git, filesystem, and process control on the Mac.

Use it instead of asking the user to do Mac steps by hand.

## Availability

The server is off by default, so the user enables it per chat. If no `macdev__*`
tools appear in your tool list or in the deferred tool catalog, ask the user to
enable Mac Development for the chat.

Connection errors mean the laptop is asleep or off the tailnet. Say so and ask
the user to wake it. Do not retry in a loop.

## Calling tools

MCPProxy exposes a small discovery surface, not every upstream tool.

1. Call `macdev__retrieve_tools` with a description of what you need.
2. Each result has an exact `name` and a `call_with` value. Invoke the tool
   through the `macdev__call_tool_*` variant named by `call_with`, passing that
   exact `name`.
3. When a returned signature is marked lossy (`~`) or is unclear, call
   `macdev__describe_tool` for the full schema before invoking it.

Call `macdev__retrieve_tools` and `macdev__describe_tool` directly. Only names
that `retrieve_tools` returned go through `call_tool_*`; do not guess upstream
tool names.

## Keep the Mac awake while you work

The user often closes the lid while agents work. Hold an Amphetamine session for
the whole time you use the Mac, so it stays awake with the lid closed and the
user sees the session in the menu bar. Do not use `caffeinate`: it shows nothing
in the menu bar, and it cannot stop lid-close sleep on battery.

Run these through Desktop Commander's `start_process`. Never spend a separate
tool call checking or renewing the session; put the keep-awake line in front of a
shell command you are running anyway, joined with `;`:

```sh
osascript -e 'tell application "Amphetamine"' -e 'set r to session time remaining' -e 'if not (session is active) or (r > 0 and r < 1500) then start new session with options {duration:30, interval:minutes, displaySleepAllowed:false}' -e 'end tell'
```

The line prints nothing. It starts a 30-minute session when none is active and
renews one with under 25 minutes left. It leaves alone a session with longer to
run, and an indefinite session (which reports 0), so it never shortens one the
user started. Add it to your first Mac command and to Mac commands after that
when at least 10 minutes have passed. The Mac then stays awake while you work
and sleeps at most 30 minutes after your last command, even if your chat dies.
Before a long XcodeBuildMCP build or test, run it on its own once.

When your Mac work is finished, including after a failure, end the session if
your first keep-awake line started it, so the Mac sleeps right away:
`osascript -e 'tell application "Amphetamine" to end session'`. If the user
said other agents are also working on the Mac, skip this and let the timer run
out instead. Always keep `displaySleepAllowed:false`. When the display is
allowed to sleep, the user's Mac still sleeps with the lid closed and stops
running processes.
To find out whether your line started the session, run
`osascript -e 'tell application "Amphetamine" to session is active'` before your
first keep-awake line, in the same command.

Do not change Amphetamine's preferences, such as closed-display mode or
Triggers. The user's defaults already keep the Mac awake with the lid closed and
end the session below 10% battery.

## Before building

XcodeBuildMCP builds what is on the Mac's disk, not what is in the Linux
workspace. Get the Mac checkout ready first with Desktop Commander:

1. Find or clone the repository on the Mac and check out the branch under test.
   Push from the workspace first so the Mac can fetch it.
2. Update submodules.
3. Run any project generation step the repository uses (XcodeGen, Tuist, or a
   script) so the `.xcodeproj` or `.xcworkspace` exists and is current.

Then build, test, or run through XcodeBuildMCP, and report those results as Mac
or Xcode validation, separate from anything validated on Linux.

## Care on the user's Mac

This is the user's personal laptop, not a disposable workspace. Stay inside the
project checkout and Xcode's own build and simulator state. Do not change system
settings, install software, or delete files outside the checkout unless the user
asked for it.
