---
name: codepen
description: Pull CodePen Pens into a repository as reference code, preview them, and publish component prototypes as Pens for the user to try, using the `cdpn` CLI (codepen-commander). Use when the user mentions CodePen, a Pen URL, their `ref`-tagged Pens, or asks for a prototype they can try on CodePen.
---

# CodePen

`cdpn` is installed globally and reads `CODEPEN_API_KEY` from the environment (check with `cdpn auth status`). The key belongs to the user's free CodePen account. Commands that can prompt (clone, push, init) need their flags supplied, since agent shells have no terminal.

## What the key can reach

Only Pens in the user's own account, including their forks. Someone else's Pen returns 404 even when public. If the user names one, ask them to fork it on codepen.io and tag the fork `ref` (plus topic tags), then use the fork. Hearts and bookmarks are not reachable.

Free plan limits: 3 new Pens or forks a day, 3 files per Pen, 100 requests an hour. Every Pen is public, and public Pens are MIT licensed.

## Using Pens as references

1. Find them: `cdpn list --tags ref` (up to 3 tags, comma-separated; add `--json` for IDs, tags and descriptions).
2. Clone into the repository: `cdpn clone <url-or-id> references/codepen/<slug>`. Classic Pens come down as plain `index.html`, `style.css` and `script.js` without a `.cdpn.json`.
3. Add `references/codepen/<slug>/README.md` with the original Pen URL, the author and "MIT licensed (CodePen public Pen)".
4. Build the component the project's way: its framework, components, tokens and libraries. Do not paste the Pen's code in as-is.

## Previewing

- A cloned Pen: `cdpn serve references/codepen/<slug> --port <port>` and give the user the forwarded port, or have them open `index.html` with Live Preview.
- Any public Pen without cloning: give the user `https://codepen.io/<user>/embed/<id>?default-tab=result` for Simple Browser. The normal `/pen/` URL shows a blank page there.

## Prototypes for the user to try

For back-and-forth on a component design, publish it as one Pen and update that Pen each round:

1. Put the prototype in `prototypes/codepen/<slug>/` (at most 3 files) and run `cdpn init prototypes/codepen/<slug> --title "<title>" --access Public --tags prototype`.
2. `cdpn push prototypes/codepen/<slug> -m "<what changed>"`. The first push creates the Pen. Later pushes save new versions of the same Pen and wait for the build; fix any build errors before sending the link.
3. Give the user the Pen URL from `.cdpn.json` and say what changed.

Ask before committing `prototypes/` to the repository. Do not deploy, delete or change the privacy of Pens unless the user asks.
