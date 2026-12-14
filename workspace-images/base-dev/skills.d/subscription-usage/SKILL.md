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
codexbar usage --provider claude --source auto --json | jq '.[] | {provider, error: .error.message, labels: .rateWindowLabels, primary: .usage.primary, secondary: .usage.secondary, tertiary: .usage.tertiary, modelWeekly: [.usage.extraRateWindows[]? | {id, title, usedPercent: .window.usedPercent, resets: (.window.resetsAt // .window.resetDescription)}], modelBreakdown: [.usage.details[]?.rows[]? | select(.id == "claude-model-breakdown") | .value], pace}'
```

The workspace image sets `CODEXBAR_CONFIG` to the same provider config as the host's usage dashboard. The Alibaba Token Plan needs that config, because without its `intl-personal` region the check fails with "unsupported Token Plan usage response".

Each of `primary`, `secondary` and `tertiary` is one limit window, named in `labels`, and `null` when the plan has no such window. `usedPercent` is the share of that window already used. `windowMinutes` gives the window's length: 300 is the five-hour session, 10080 is the week, and 43200 is the month. `resetsAt` or `resetDescription` says when the window starts again.

| Provider | Windows |
|---|---|
| `claude` | Session (5 hours) and Weekly, plus a weekly window for each model that has its own limit, listed in `modelWeekly`. Claude returns no `pace`, but `resetDescription` says how far into the window you are, for example "day 4 of 7". |
| `codex` | Session (5 hours) and Weekly, with a `pace` summary for each. `resetCredits.available` counts free full resets that the user can redeem. |
| `alibaba-token-plan` | Credits, a single monthly window, with a `pace` summary. |

`pace.<window>.summary` compares the usage so far with an even spend across the window. For example, "12% in reserve | Expected 39% used | Lasts until reset" means you are 12 points under an even spend and the window will last.

### Claude's model-only weekly window

Some Claude models have a weekly limit of their own on top of the general weekly limit. Claude Fable is one: its "Fable only" window has the `id` `claude-weekly-scoped-fable` in `modelWeekly`. That window runs out before the general weekly window. So when you run on a Fable model (`cliproxy-claude/claude-fable-*`), the "Fable only" window is your real weekly limit. When you run on another Claude model, such as Opus or Sonnet, ignore the "Fable only" window. Apply the same rule to any other `claude-weekly-scoped-<model>` window: it matters only to that model.

CodexBar reads the model-only windows from Claude's per-model breakdown, which Claude rate-limits. When the breakdown is rate-limited, `modelWeekly` is empty and `modelBreakdown` says so, for example "Per-model breakdown unavailable (rate limited until 10:07pm)". If you run on a Fable model and the "Fable only" window is missing, do not read the gap as zero usage. Treat the Fable window as unknown, assume at least the "economise" band below, and read it again at your next regular check after the time given.

If the output has an `error`, report the message to the user once and continue as if you were in the "economise" band below. Do not retry the command in a loop: Claude in particular rate-limits frequent usage reads.

## 3. Check regularly

Check at the start of any task that will take more than a few steps. Check again after each major step, or about every 15 tool calls, whichever comes first. Also check before anything costly, such as spawning a subagent, running a long build or test suite, or reading a large file or log. The check itself is cheap, because the `jq` filter keeps its output to a few lines. Mention the numbers to the user only when they change what you do.

## 4. Pace the work

### What each window means

The windows run out on different timescales, so running out of each one costs something different.

- **Session (five hours).** This window limits how fast you spend. When it runs out, every chat on that subscription stops, but only until the reset, which is at most five hours away. A high session reading is a reason to slow down. For example, run one subagent instead of two, or do steps one after another instead of in parallel. It is not a reason to cut the task's scope, because the usage comes back soon. If the session runs out shortly before its reset, pausing until the reset is often the cheapest choice; tell the user when it resets.
- **Weekly.** This window limits how much work fits in the week. When it runs out, every chat on that subscription stops for up to several days, including the user's own work. A weekly window that is ahead of its pace is therefore serious even when the session reading is low. The weekly reading decides what is worth doing at all. For example, skip optional extras, nice-to-have refactors and repeated verification that will not change the result.
- **Model-only weekly, such as "Fable only".** This window works like the general weekly window, but only for that model, and it runs out first. When it is getting low, the work can continue on another model of the same subscription, which uses only the general weekly window. Suggest that switch to the user, for example running subagents on Claude Opus instead of Fable, rather than stopping.
- **Monthly credits (Alibaba).** This window works like a weekly window on a longer timescale; judge it by its `pace`.

### Bands

Find the band for each window that applies to your model, then act on the strictest one. A window applies unless it is another model's model-only window. "Ahead of pace" means more is used than an even spend across the window would allow by now. Codex and Alibaba give this as `pace`; for Claude, compare `usedPercent` with how far into the window you are, for example 60% used on "day 3 of 7".

| Band | Session (5 hours) | Weekly, model-only weekly or monthly | What to do |
|---|---|---|---|
| Normal | Under 60% | Under 60% and not ahead of pace | Work normally, but still prefer cheap steps where they give the same answer. |
| Economise | 60% to 85% | 60% to 85%, or ahead of pace | Do not spawn new subagents. Use targeted searches and line ranges instead of whole files. Run only the tests that cover your change. Batch independent tool calls. Tell the user which window is getting low. |
| Wrap up | Over 85% | Over 85% | For the session window, tell the user when it resets and finish the current step before it runs out. For a weekly or monthly window, finish the current step to a safe, committed and pushed state, list what remains, and ask whether to continue. |
| Stop | 95% or more | 95% or more | Stop and report where the work stands, unless the user has told you to continue regardless. For the session window, say when it resets so the user can resume then. |

## 5. Judge effort against reward

Before each costly step, ask whether its result will change what you do next. Here are some examples.

- Rerunning a ten-minute test suite after a comment-only edit costs a lot and tells you nothing new, so skip it.
- Reading a 5,000-line log in full fills your context. Search it for the error first, or pipe it through `distill`.
- A subagent duplicates the context it needs. Delegate only work that is large and separate from yours.
- Rereading a file you read a few steps earlier is wasted usage unless the file may have changed.
- Retrying a failing command unchanged rarely helps. Reason about the cause before running it again.

Spend usage freely on the steps that decide whether the task is correct, such as the tests that cover the change. The goal is to finish the user's task within the remaining usage, not to minimise usage for its own sake.
