---
name: subscription-usage
description: Check how much of the user's AI subscription the agent's own model has left, with the codexbar CLI, and pace the work to fit. Use at the start of a multi-step task, every few steps while it runs, before costly steps such as spawning subagents or long builds, and when the user asks about usage or limits.
---

# Subscription usage

Every chat model here runs on one of the user's subscriptions. Those subscriptions are shared with the user's other chats, CLIs and their own use, so a limit you exhaust also stops everything else. Check the remaining usage as you work, and spend it where it changes the result.

## 1. Work out which subscription you run on

Coder does not tell a running agent which model it is. The workspace exports `CODER_CHAT_ID`, but the workspace's own credentials cannot read the chat through the Coder API (it answers 401), and no `/api/v2/workspaceagents/me` route returns the model. Work it out like this instead.

1. If the user, or the parent agent that spawned you, named your model, use that model.
2. Otherwise use what you know about your own model family. For example, a Claude model runs on Claude, and a GPT model runs on Codex.
3. Map the model to a CodexBar provider with the table below. If you have the `list_subagent_models` tool, find your model's entry by its `display_name`; the prefix of its `model` field names the subscription.
4. If you still cannot tell, ask the user once, then remember the answer for the rest of the chat.

| Model prefix in Coder | Subscription | `codexbar` provider |
|---|---|---|
| `cliproxy-claude/` | Claude Max | `claude` |
| `cliproxy-codex/` | ChatGPT (Codex) | `codex` |
| `bcp/` | Alibaba Token Plan (Qwen, GLM, DeepSeek) | `alibaba-token-plan` |
| `kiro/`, `cerebras/`, `groq/`, `codestral/`, `opencode-zen/`, `free-tier` | Free routes | none |

A Claude model is on the Claude Max plan unless its `model` starts with `kiro/`. For example, `kiro/claude-sonnet-4.5` runs free through Kiro. The free routes have rate limits but no usage that CodexBar can read, so there is nothing to check for them.

When you spawn a subagent on another model, check that model's subscription as well.

## 2. Read the usage

Run this command, replacing `claude` with the provider from the table:

```bash
codexbar usage --provider claude --source auto --json | jq '.[] | {provider, error: .error.message, labels: .rateWindowLabels, primary: .usage.primary, secondary: .usage.secondary, tertiary: .usage.tertiary, pace}'
```

The workspace image sets `CODEXBAR_CONFIG` to the same provider config as the host's usage dashboard. The Alibaba Token Plan needs that config, because without its `intl-personal` region the check fails with "unsupported Token Plan usage response".

Each of `primary`, `secondary` and `tertiary` is one limit window, named in `labels`, and `null` when the plan has no such window. `usedPercent` is the share of that window already used. `windowMinutes` gives the window's length: 300 is the five-hour session, 10080 is the week, and 43200 is the month. `resetsAt` or `resetDescription` says when the window starts again.

| Provider | Windows |
|---|---|
| `claude` | Session (5 hours) and Weekly. Claude returns no `pace`, but `resetDescription` says how far into the window you are, for example "day 4 of 7". |
| `codex` | Session (5 hours) and Weekly, with a `pace` summary for each. `resetCredits.available` counts free full resets that the user can redeem. |
| `alibaba-token-plan` | Credits, a single monthly window, with a `pace` summary. |

`pace.<window>.summary` compares the usage so far with an even spend across the window. For example, "12% in reserve | Expected 39% used | Lasts until reset" means you are 12 points under an even spend and the window will last.

If the output has an `error`, report the message to the user once and continue as if you were in the "economise" band below. Do not retry the command in a loop: Claude in particular rate-limits frequent usage reads.

## 3. Check regularly

Check at the start of any task that will take more than a few steps. Check again after each major step, or about every 15 tool calls, whichever comes first. Also check before anything costly, such as spawning a subagent, running a long build or test suite, or reading a large file or log. The check itself is cheap, because the `jq` filter keeps its output to a few lines. Mention the numbers to the user only when they change what you do.

## 4. Pace the work

Read the most constrained window: the highest `usedPercent`, or the window furthest ahead of its pace.

| Band | When | What to do |
|---|---|---|
| Normal | Every window under 60% and not ahead of pace | Work normally, but still prefer cheap steps where they give the same answer. |
| Economise | A window between 60% and 85%, or the weekly window ahead of pace | Do not spawn new subagents. Use targeted searches and line ranges instead of whole files. Run only the tests that cover your change. Batch independent tool calls. Tell the user which window is getting low. |
| Wrap up | A window over 85% | Tell the user. Finish the current step to a safe, committed and pushed state, list what remains, and ask whether to continue. |
| Stop | A window at 95% or more | Stop and report where the work stands, unless the user has told you to continue regardless. |

A session window that resets within the hour matters less than a weekly window that is ahead of pace. Weigh the time to reset along with the percentage.

## 5. Judge effort against reward

Before each costly step, ask whether its result will change what you do next. Here are some examples.

- Rerunning a ten-minute test suite after a comment-only edit costs a lot and tells you nothing new, so skip it.
- Reading a 5,000-line log in full fills your context. Search it for the error first, or pipe it through `distill`.
- A subagent duplicates the context it needs. Delegate only work that is large and separate from yours.
- Rereading a file you read a few steps earlier is wasted usage unless the file may have changed.
- Retrying a failing command unchanged rarely helps. Reason about the cause before running it again.

Spend usage freely on the steps that decide whether the task is correct, such as the tests that cover the change. The goal is to finish the user's task within the remaining usage, not to minimise usage for its own sake.
