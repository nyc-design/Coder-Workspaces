"""Fill the capability callouts of wireframes from a capability note, and check that every capability is drawn.

Run it with the note of the service the web app calls: `python3 cap_callouts.py <note>`. With `--check` it
writes nothing and only reports.

The note names the drawing of each page under the page's heading, as a Markdown link on a line that starts
with "Wireframe:". In the drawing, a callout is a text element whose first line is `CAP: <key>`. The key is an
endpoint such as `GET /library`, an endpoint and a part of the text such as `GET /library | search`, a part
of a CAP line's text such as `rename a save slot`, or `unmapped` for every line of the page without an
endpoint. This script keeps the first line and replaces the lines under it with the matching CAP lines of the
note, so a callout is never numbered and never typed twice. Everything else in the drawing is left as it is.

A text element whose first line starts with `COMMENT:` is a review comment the user left in the editor. The
script prints every such comment, so whoever runs it sees them, and leaves the element as it is.

The script exits with status 1 when a CAP line of a page is in no callout, when a callout matches no CAP line,
when a page has no drawing, and with `--check` when a callout's text is out of date.
"""

import json
import os
import re
import subprocess
import sys
import tempfile
import textwrap
from dataclasses import dataclass
from pathlib import Path

CAP_LINE = re.compile(r"^- CAP\(([^()]*)\): (.*)$")
ENDPOINT_LABEL = re.compile(r"^#.+: ([A-Z]+ /\S*)$")
ENDPOINT_KEY = re.compile(r"^[A-Z]+ /")
WIREFRAME_LINK = re.compile(r"^Wireframe: \[[^\]]*\]\(([^)]+)\)")
CALLOUT_KEY = re.compile(r"^CAP: *(.+)$")
COMMENT = re.compile(r"^comments?:", re.IGNORECASE)
WRAP_AT = 64


@dataclass
class Capability:
    """One CAP line of the note."""

    text: str
    endpoints: list[str]  # such as ["GET /library"]; empty for a line without an endpoint
    shown: bool = False


@dataclass
class Page:
    """One consumer of the note, which is one page or modal of the web app."""

    name: str
    drawing: Path | None  # the file its "Wireframe:" line links to, or None without such a line
    capabilities: list[Capability]


def read_pages(note: Path) -> list[Page]:
    """Return the pages of `note` that have CAP lines, in the note's order."""
    pages: list[Page] = []
    for line in note.read_text().splitlines():
        if line.startswith("# Endpoints"):
            break
        if line.startswith("## "):
            pages.append(Page(line[3:].strip(), None, []))
        elif pages and (link := WIREFRAME_LINK.match(line)):
            pages[-1].drawing = (note.parent / link.group(1)).resolve()
        elif pages and (cap := CAP_LINE.match(line)):
            labels = [label.strip() for label in cap.group(1).split(",")][1:]
            endpoints = [found.group(1) for label in labels if (found := ENDPOINT_LABEL.match(label))]
            pages[-1].capabilities.append(Capability(cap.group(2).strip(), endpoints))
    return [page for page in pages if page.capabilities]


def matching(page: Page, key: str) -> list[Capability]:
    """Return the capabilities of `page` that the callout key `key` selects."""
    key, _, only = (part.strip() for part in key.partition("|"))
    if key.lower() == "unmapped":
        found = [capability for capability in page.capabilities if not capability.endpoints]
    elif ENDPOINT_KEY.match(key):
        found = [capability for capability in page.capabilities if key in capability.endpoints]
    else:
        found = [capability for capability in page.capabilities if key.lower() in capability.text.lower()]
    return [capability for capability in found if only.lower() in capability.text.lower()]


def callout_text(first_line: str, capabilities: list[Capability]) -> str:
    """Return the full text of a callout: its key line, then one wrapped bullet per capability."""
    lines = [first_line]
    for capability in capabilities:
        bullet = textwrap.wrap(capability.text, WRAP_AT)
        # The endpoint stays in one piece: on the last line when it fits there, otherwise on its own line.
        endpoints = "[" + (", ".join(capability.endpoints) or "unmapped") + "]"
        if len(bullet[-1]) + len(endpoints) < WRAP_AT:
            bullet[-1] += " " + endpoints
        else:
            bullet.append(endpoints)
        lines += ["- " + bullet[0]] + ["  " + rest for rest in bullet[1:]]
    return "\n".join(lines)


def measure(texts: list[dict]) -> list[dict]:
    """Return the size the `excalidraw` command line gives each text, as elements in the same order.

    Each entry of `texts` has `text`, `fontSize` and `fontFamily`.
    """
    skeletons = [{"type": "text", "x": 0, "y": 0} | text for text in texts]
    with tempfile.TemporaryDirectory() as folder:
        source, target = Path(folder, "in.json"), Path(folder, "out.excalidraw")
        source.write_text(json.dumps({"type": "excalidraw", "version": 2, "elements": skeletons}))
        subprocess.run(
            ["excalidraw", "render", str(source), "--out", str(target)],
            check=True,
            capture_output=True,
        )
        return json.loads(target.read_text())["elements"]


def update_drawing(page: Page, note: Path, check_only: bool) -> list[str]:
    """Fill the callouts of the drawing of `page`, and return the problems found.

    `note` is the capability note, which every callout gets a link to. With `check_only` the drawing is
    not written, and a callout whose text would change is a problem.
    """
    where = f"{page.name}: "
    if page.drawing is None:
        return [where + 'the note has no "Wireframe:" link under this heading']
    if not page.drawing.exists():
        return [where + f"the drawing {page.drawing} does not exist"]
    scene = json.loads(page.drawing.read_text())
    problems, changed = [], []
    for element in scene["elements"]:
        first_line = (element.get("text") or "").split("\n")[0].strip()
        if element["type"] != "text" or element.get("isDeleted"):
            continue
        if COMMENT.match(first_line):
            print(f"comment in {page.drawing.name}: " + " ".join(element["text"].split()))
        key = CALLOUT_KEY.match(first_line)
        if not key:
            continue
        capabilities = matching(page, key.group(1))
        if not capabilities:
            problems.append(where + f'the callout "{first_line}" matches no CAP line of this page')
            continue
        for capability in capabilities:
            capability.shown = True
        text = callout_text(first_line, capabilities)
        link = os.path.relpath(note, page.drawing.parent)
        if element["text"] != text or element.get("link") != link:
            changed.append((element, text, link))
    problems += [
        where + f"no callout shows the CAP line: {capability.text}"
        for capability in page.capabilities
        if not capability.shown
    ]
    if changed and check_only:
        problems.append(where + f"{len(changed)} callouts of {page.drawing.name} are out of date")
    elif changed:
        sizes = measure(
            [
                {
                    "text": text,
                    "fontSize": element["fontSize"],
                    "fontFamily": element.get("fontFamily", 1),
                }
                for element, text, _ in changed
            ]
        )
        for (element, text, link), size in zip(changed, sizes, strict=True):
            element |= {"text": text, "originalText": text, "link": link}
            element |= {"width": size["width"], "height": size["height"]}
        page.drawing.write_text(json.dumps(scene, indent=1))
        print(f"updated {len(changed)} callouts in {page.drawing.name}")
    return problems


def main() -> None:
    arguments = [argument for argument in sys.argv[1:] if argument != "--check"]
    if len(arguments) != 1:
        raise SystemExit("usage: cap_callouts.py [--check] <capability note>")
    note = Path(arguments[0]).resolve()
    problems = [
        problem for page in read_pages(note) for problem in update_drawing(page, note, "--check" in sys.argv[1:])
    ]
    print("\n".join(problems) if problems else "every CAP line is in a callout")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
