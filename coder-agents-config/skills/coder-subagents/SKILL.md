---
name: coder-subagents
description: Rules for spawning child agents with spawn_agent in Coder Agents. A chat may have at most two subagents unless the user approves more, and every subagent runs on the default model unless the user named another; ask the user before choosing any other model yourself. Read before the first spawn_agent call in a chat, and whenever the user names a model for subagents.
---

# Using subagents in Coder Agents

A subagent is a child chat started with `spawn_agent`. Each one costs a full model context on the user's subscriptions, so spawn few and reuse them.

## 1. Decide whether to spawn at all

Do the work yourself when it fits in a few tool calls, or when you need its details to make the next change yourself. Spawn a subagent only for a bounded, independent task that would otherwise fill your context or hold you up. Good examples are a read-only investigation of an unfamiliar part of the repository, or a review of a finished pull request. A task you would still have to re-check line by line is not worth delegating.

## 2. At most two subagents per chat

A chat may have at most two subagents in total. Subagents you have finished with still count, because they persist and can take new work through `message_agent`. Give follow-up work to an existing subagent that already has the context, rather than spawning a new one. Call `list_agents` if you are not sure how many this chat has.

If the task would really benefit from more than two, ask the user before spawning the third. Say how many subagents you want, what each would do, and why two are not enough. For example: "I'd like a third subagent to run the Safari probe while the other two finish the API and the tests. May I?" Wait for the answer. The user's approval raises the limit to the number they approved, for this chat only.

## 3. Use the default model unless the user named one

On every `spawn_agent` call, leave out `model_config_id` and `reasoning_effort` so the configured default applies, unless the user named a model or an effort. Your own preference does not count as the user naming a model. Neither does a model you saw in a project memory, another chat or an earlier task.

If you think a different model would serve the task better, ask the user before spawning, and name the model and the reason. For example: "The subagent default is GPT-6.2 Sol. May I run this long cross-file review on Claude Opus 5 instead?" Wait for the answer, and use the default if the user declines.

When the user names a model for subagents, every `spawn_agent` call in the chat must pass that model, including calls made long after the instruction. Examples of such instructions are "use Sonnet for subagents" or "run the subagents on GPT-6.2 Sol at low effort".

1. Call `list_subagent_models` and match the user's words against each entry's `display_name` and `model`.
2. If exactly one entry matches, pass its `model_config_id` to `spawn_agent`. If the user also gave an effort, pass it as `reasoning_effort`, using one of that entry's `reasoning_efforts` values.
3. If several entries match, ask which one. For example, "GPT-6.2" matches both "GPT-6.2 Astra" and "GPT-6.2 Sol".
4. If nothing matches, tell the user and list the closest entries. Never fall back to the default model without saying so.

Keep using that model until the user names another one.

A message from a parent agent counts as the user's instruction for the subagents of that chat. A subagent cannot spawn its own subagents.

## 4. Check usage before spawning

If the `subscription-usage` skill is available, check the remaining usage of the subscription the subagent will run on before spawning it. The subagent's model is the one from step 3, or the default model in `list_subagent_models` (`is_default: true`). Do not spawn a subagent onto a subscription that is close to its limit without telling the user.

## 5. Brief and collect

Subagents have no project memory and have not seen your conversation. Give each one its goal, what you already know or have ruled out, the files it owns, the relevant project memories, and what "done" means. Tell a read-only subagent not to modify files. Collect every result with `wait_agent` before you report completion, and stop any subagent you no longer need with `interrupt_agent`.
