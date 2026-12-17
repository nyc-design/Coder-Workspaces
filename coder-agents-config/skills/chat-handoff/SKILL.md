---
name: chat-handoff
description: Save everything worth keeping from a long chat to the repository, V-NOC notes / docs, project memory or pull requests, then give the user a handoff prompt, before they run /compact or start a new chat. Use when the user asks for a handoff, a checkpoint, or says they are about to compact or start a new chat. Also use on your own initiative at a natural checkpoint in a long chat, such as a finished task, a merged or opened pull request, or a switch to an unrelated task, and then tell the user it is a good place to compact or start a new chat.
---

# Chat handoff

A long chat gets slower and more expensive every turn, because the whole
conversation is sent again with each request. Compaction replaces old messages
with an automatic summary, and a new chat starts from nothing. Both lose
whatever was only said in the conversation. A handoff writes that down first.

## When to run it

- **The user asks.** Do it right away, even in the middle of a task.
- **At a natural checkpoint, on your own initiative**, when the chat is long.
  The chat is long when it has many tool calls (roughly 150 or more), when it
  has already been compacted, or when earlier turns now show as `<<ccr:...>>`
  markers. A natural checkpoint is a point with no work half done, such as:
  - a task or pull request finished, pushed and checked;
  - waiting on the user, a review, CI or a deploy;
  - the next step is a different task or a different repository.

  Never stop in the middle of an edit, a failing check or an unpushed change
  just to hand off. Finish or reach a clean state first.

## What to save, and where

Go through the chat and keep only what a future agent could not get from the
code, git history or pull requests. Put each item in the most specific place
that applies:

| What | Where |
|---|---|
| Repository conventions, commands, pitfalls, constraints | The repository's `AGENTS.md`, one or two lines each; longer detail in linked docs |
| Design decisions and their reasons, for a specific change | The pull request description or a comment on it |
| Notes about specific code, if the repository has `.vnoc/` | V-NOC notes / docs (vnoc skill) |
| The user's preferences, corrections, decisions, deadlines, and work spanning repositories | Coder project memory (`save_memory`, or `consolidate_memory` to replace an outdated one) |
| Remaining work | The handoff prompt's **Next** section, and project memory when the work spans several chats |

Follow the usual rules for each place: commit and push repository changes on a
feature branch, convert relative dates to absolute dates in memories, and never
save secrets. Update or delete memories and docs the chat proved wrong. Skip a
place when nothing new belongs there; do not write filler.

## The handoff prompt

Then give the user one prompt, in a fenced code block so it is easy to copy.
Write it for an agent that has never seen this chat. It names things in full and
points to where the detail lives instead of repeating it. Include:

1. **Goal**: what the user is trying to achieve overall, in one or two sentences.
2. **Done**: what is finished, with pull request links and branch names.
3. **State**: the workspace, repository, worktree path and branch to continue
   in; anything running, deployed or waiting on review or CI.
4. **Next**: the next concrete steps, in order, and any decision still
   waiting on the user.
5. **Read first**: the memories by name, docs and pull requests to read
   before starting.

Keep it under about 300 words. The prompt works the same way after `/compact`
in this chat or pasted into a new chat.

## Compact or new chat

End with one sentence recommending one of the two:

- **`/compact`** when the next step continues the same task in the same
  workspace, so the chat keeps its workspace, tools and sub-agents.
- **A new chat** when the next step is a different task or repository, when
  the user may want a different model or effort, or when this chat has already
  been compacted more than once, because each summary loses more detail.

When you ran the handoff on your own initiative, say plainly that this is a
good place to compact or start a new chat, and then stop and wait for the user.
