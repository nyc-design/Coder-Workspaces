"""Draw mobile wireframes whose callouts are read from a capability note.

A project copies this file next to its own pages file. The pages file calls `setup`, defines one function per
page or modal that returns a `Page`, and calls `run` with those functions. Each page becomes one .excalidraw
file with one or more phone screens. A callout beside the phone gives, for one element of the screen, the CAP
lines of the note that the element serves and their endpoint label, or "unmapped" while a line has no endpoint.

The CAP text is read from the note, so a callout and a CAP line are matched by their text or endpoint and never
by a number. `run` stops with a message when a CAP line is on no screen, when a callout matches no CAP line, and
when the note has a page with no drawing. With `--check`, `run` only reports drawings that no longer match.
"""

import json
import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path

NOTE = Path()  # the capability note; set by setup()
OUT = Path()  # the folder the drawings are written to; set by setup()
TABS: list[str] = []  # the bottom tabs of the phone; set by setup()

PHONE_W, PHONE_H = 417, 896
BODY_TOP, BODY_BOTTOM = 118, 828
PAD = 16
INNER_W = PHONE_W - 2 * PAD
NOTE_GAP, NOTE_W = 44, 760
PITCH = PHONE_W + NOTE_GAP + NOTE_W
INK, GREY, BLUE, FILL, PICTURE = "#1e1e1e", "#868e96", "#1971c2", "#e9ecef", "#a5d8ff"
CAP_LINE = re.compile(r"^- CAP\(([^()]*)\): (.*)$")
ENDPOINT = re.compile(r"^[A-Z]+ /")
ENDPOINT_LABEL = re.compile(r"^(.+): ([A-Z]+ /\S*)$")


@dataclass
class Cap:
    """One CAP line of the capability note."""

    page: str
    endpoint: str  # "GET /sources", or "unmapped" for a task without an endpoint
    label: str  # the TodoForge label, such as "Sources Page: GET /sources"
    text: str
    shown: bool = False


@dataclass
class Calls:
    """A callout for CAP lines of the page.

    `match` is either an endpoint such as "GET /sources", which selects every CAP line with that endpoint, or
    part of a CAP line's text, which selects the lines containing it. `only` narrows an endpoint match to the
    lines whose text contains it, for when several elements of a page share one endpoint.
    """

    match: str
    only: str | None = None


@dataclass
class Hint:
    """A callout that only explains navigation, such as which modal a tap opens."""

    text: str


def setup(note: str | Path, out: str | Path, tabs: list[str]) -> None:
    """Set the capability note to read, the folder to write drawings to, and the phone's bottom tabs."""
    global NOTE, OUT, TABS
    NOTE, OUT, TABS = Path(note).resolve(), Path(out).resolve(), tabs


def read_caps() -> list[Cap]:
    """Read every CAP line of the capability note, one Cap per endpoint label of the line.

    A line without an endpoint label counts as unmapped.
    """
    caps = []
    for line in NOTE.read_text().splitlines():
        match = CAP_LINE.match(line)
        if not match:
            continue
        page, *labels = [item.strip() for item in match.group(1).split(",")]
        endpoints = [
            found
            for label in labels
            if (found := ENDPOINT_LABEL.match(label.removeprefix("#")))
        ]
        for endpoint in endpoints:
            caps.append(Cap(page, endpoint.group(2), endpoint.group(0), match.group(2)))
        if not endpoints:
            caps.append(Cap(page, "unmapped", "unmapped", match.group(2)))
    return caps


@dataclass
class Page:
    """One page or modal: its CAP lines from the note and the phone screens that show them."""

    name: str  # the consumer of the CAP lines, such as "Sources Page"
    file_name: str
    caps: list[Cap] = field(default_factory=list)
    screens: list["Screen"] = field(default_factory=list)

    def __post_init__(self):
        self.caps = [cap for cap in read_caps() if cap.page == self.name]
        if not self.caps:
            raise SystemExit(f"the note has no CAP lines for '{self.name}'")

    def screen(
        self, caption: str, tab: str | None, sheet: str | None = None
    ) -> "Screen":
        self.screens.append(Screen(self, len(self.screens), caption, tab, sheet))
        return self.screens[-1]

    def resolve(self, calls: Calls) -> list[Cap]:
        """Return the CAP lines a callout stands for, and mark them as shown."""
        if ENDPOINT.match(calls.match) or calls.match == "unmapped":
            found = [cap for cap in self.caps if cap.endpoint == calls.match]
            found = [
                cap
                for cap in found
                if calls.only is None or calls.only.lower() in cap.text.lower()
            ]
        else:
            found = [
                cap for cap in self.caps if calls.match.lower() in cap.text.lower()
            ]
        if not found:
            raise SystemExit(f"{self.name}: no CAP line matches the callout {calls}")
        for cap in found:
            cap.shown = True
        return found

    def skeleton(self) -> list[dict]:
        """Return the elements of the whole drawing, and fail when a CAP line is on no screen."""
        missing = [f"{cap.label} | {cap.text}" for cap in self.caps if not cap.shown]
        if missing:
            raise SystemExit(
                f"{self.name}: CAP lines on no screen:\n  " + "\n  ".join(missing)
            )
        elements = [text_element(0, -92, self.name, 32)]
        for screen in self.screens:
            elements.append(text_element(screen.x0, -38, screen.caption, 18, GREY))
            elements += phone_chrome(screen) + screen.elements
        return elements


def text_element(x, y, text, size=14, color=INK, family=1) -> dict:
    return {
        "type": "text",
        "x": x,
        "y": y,
        "text": text,
        "fontSize": size,
        "fontFamily": family,
        "strokeColor": color,
    }


class Screen:
    """One phone screen. Widgets stack downwards from `self.y`, and notes stack beside the phone."""

    def __init__(
        self,
        page: "Page",
        index: int,
        caption: str,
        tab: str | None,
        sheet: str | None = None,
    ):
        self.page = page
        self.x0 = index * PITCH
        self.caption = caption
        self.tab = tab
        self.elements: list[dict] = []
        self.y = BODY_TOP
        self.note_y = 0
        self.left = self.x0 + PAD
        if sheet:
            self._rect(
                self.x0 + 2,
                42,
                PHONE_W - 4,
                PHONE_H - 44,
                bg=GREY,
                stroke="transparent",
                opacity=35,
                radius=False,
            )
            self._rect(self.x0 + 2, 170, PHONE_W - 4, PHONE_H - 172, bg="#ffffff")
            self._text(self.left, 184, sheet, 20)
            self._text(self.x0 + PHONE_W - 36, 184, "X", 18)
            self.y = 226

    # drawing helpers
    def _rect(
        self,
        x,
        y,
        w,
        h,
        bg="transparent",
        stroke=INK,
        label=None,
        label_color=INK,
        fill="solid",
        opacity=100,
        radius=True,
        size=12,
    ):
        element = {
            "type": "rectangle",
            "x": x,
            "y": y,
            "width": w,
            "height": h,
            "backgroundColor": bg,
            "strokeColor": stroke,
            "fillStyle": fill,
            "strokeWidth": 1,
            "roughness": 0,
            "opacity": opacity,
        }
        if radius:
            element["roundness"] = {"type": 3}
        if label:
            element["label"] = {
                "text": label,
                "fontSize": size,
                "fontFamily": 1,
                "strokeColor": label_color,
            }
        self.elements.append(element)

    def _text(self, x, y, text, size=14, color=INK, family=1):
        self.elements.append(text_element(x, y, text, size, color, family))

    def _note(self, y_mid: float, notes: list[Calls | Hint] | None):
        """Write the callouts of one widget beside the phone and join them to the widget."""
        if not notes:
            return
        note_x = self.x0 + PHONE_W + NOTE_GAP
        top = max(self.note_y, y_mid - 9)
        edge = self.x0 + PHONE_W - PAD + 4
        line = {
            "type": "line",
            "x": edge,
            "y": y_mid,
            "points": [[0, 0], [note_x - 8 - edge, top + 9 - y_mid]],
        }
        self.elements.append(
            line
            | {
                "strokeColor": BLUE,
                "strokeWidth": 1,
                "strokeStyle": "dashed",
                "roughness": 0,
            }
        )
        for note in notes:
            if isinstance(note, Hint):
                self._text(note_x, top, note.text, 13, GREY)
                top += 22
                continue
            caps = self.page.resolve(note)
            for position, cap in enumerate(caps):
                self._text(note_x, top, cap.text, 13)
                top += 17
                if position + 1 == len(caps) or caps[position + 1].label != cap.label:
                    self._text(note_x, top, cap.label, 13, BLUE, family=3)
                    top += 25
        self.note_y = top + 6

    def _advance(self, height: float):
        self.y += height + 8
        if self.y > BODY_BOTTOM + 8:
            raise SystemExit(f"screen '{self.caption}' is too tall: {self.y}")

    # widgets
    def heading(self, text, notes=None):
        self._text(self.left, self.y + 4, text, 18)
        self._note(self.y + 14, notes)
        self._advance(28)

    def text(self, text, notes=None, color=GREY):
        self._text(self.left, self.y, text, 13, color)
        self._note(self.y + 9, notes)
        self._advance(18 * (text.count("\n") + 1))

    def input(self, placeholder, notes=None):
        self._rect(self.left, self.y, INNER_W, 36)
        self._text(self.left + 10, self.y + 9, placeholder, 14, GREY)
        self._note(self.y + 18, notes)
        self._advance(36)

    def field(self, label, value, notes=None):
        self._text(self.left, self.y, label, 12, GREY)
        self._rect(self.left, self.y + 18, INNER_W, 34)
        self._text(self.left + 10, self.y + 26, value, 14)
        self._text(self.left + INNER_W - 22, self.y + 26, "v", 14, GREY)
        self._note(self.y + 35, notes)
        self._advance(52)

    def row(self, title, sub=None, actions=(), notes=None, thumb=False):
        height = 54 if sub else 40
        self._rect(self.left, self.y, INNER_W, height, bg="#ffffff")
        text_x = self.left + 10
        if thumb:
            self._rect(
                self.left + 6,
                self.y + 6,
                height - 12,
                height - 12,
                bg=PICTURE,
                fill="cross-hatch",
            )
            text_x += height - 6
        self._text(text_x, self.y + (8 if sub else 11), title, 14)
        if sub:
            self._text(text_x, self.y + 30, sub, 11, GREY)
        right = self.left + INNER_W - 6
        for action in reversed(actions):
            width = len(action) * 7.5 + 16
            self._rect(
                right - width,
                self.y + (height - 26) / 2,
                width,
                26,
                bg=FILL,
                label=action,
            )
            right -= width + 5
        self._note(self.y + height / 2, notes)
        self._advance(height)

    def buttons(self, labels, notes=None, primary=None):
        x = self.left
        for label in labels:
            width = len(label) * 8.5 + 26
            dark = label == primary
            self._rect(
                x,
                self.y,
                width,
                34,
                bg="#000000" if dark else FILL,
                label=label,
                label_color="#ffffff" if dark else INK,
                size=13,
            )
            x += width + 8
        self._note(self.y + 17, notes)
        self._advance(34)

    def chips(self, labels, active=None, notes=None):
        x = self.left
        for label in labels:
            width = len(label) * 7.5 + 20
            dark = label == active
            self._rect(
                x,
                self.y,
                width,
                26,
                bg="#000000" if dark else "#ffffff",
                label=label,
                label_color="#ffffff" if dark else INK,
            )
            x += width + 6
        self._note(self.y + 13, notes)
        self._advance(26)

    def picture(self, height, label=None, notes=None):
        self._rect(
            self.left,
            self.y,
            INNER_W,
            height,
            bg=PICTURE,
            fill="cross-hatch",
            label=label,
            size=14,
        )
        self._note(self.y + height / 2, notes)
        self._advance(height)

    def grid(self, rows, notes=None):
        for row in range(rows):
            for column in range(3):
                self._rect(
                    self.left + 6 + column * 124,
                    self.y + row * 80,
                    112,
                    70,
                    bg=PICTURE,
                    fill="cross-hatch",
                )
        self._note(self.y + 35, notes)
        self._advance(rows * 80 - 10)


def phone_chrome(screen: Screen) -> list[dict]:
    """Draw the phone outline, the status bar, the menu button and the four bottom tabs of one screen."""
    chrome = Screen.__new__(Screen)
    chrome.elements = []
    x = screen.x0
    chrome._rect(x, 0, PHONE_W, PHONE_H, radius=False)
    chrome._text(x + 16, 8, "10:47", 14)
    chrome._rect(x + PHONE_W - 50, 10, 30, 13, radius=False)
    for offset in (0, 6, 12):
        chrome.elements.append(
            {
                "type": "line",
                "x": x + 24,
                "y": 74 + offset,
                "points": [[0, 0], [18, 0]],
                "strokeColor": INK,
                "strokeWidth": 2,
                "roughness": 0,
            }
        )
    chrome._text(x + 54, 68, "Menu", 18)
    chrome.elements.append(
        {
            "type": "line",
            "x": x,
            "y": 108,
            "points": [[0, 0], [PHONE_W, 0]],
            "strokeColor": GREY,
            "strokeWidth": 1,
            "roughness": 0,
        }
    )
    for number, tab in enumerate(TABS):
        active = tab == screen.tab
        chrome._rect(
            x + 16 + number * 98,
            839,
            91,
            41,
            bg="#000000" if active else FILL,
            label=tab,
            label_color="#ffffff" if active else INK,
            size=14,
        )
    return chrome.elements


def texts_of(elements: list[dict]) -> list[str]:
    """Return the text of every element, sorted, with a shape's label counted as text."""
    texts = []
    for element in elements:
        if element["type"] == "text":
            texts.append(element.get("originalText") or element["text"])
        elif "label" in element:
            texts.append(element["label"]["text"])
    return sorted(texts)


def write(page: Page, check_only: bool) -> bool:
    """Write the drawing of one page, or with `check_only` report whether the committed drawing matches."""
    skeleton = page.skeleton()
    target = OUT / f"{page.file_name}.excalidraw"
    if check_only:
        current = (
            texts_of(json.loads(target.read_text())["elements"])
            if target.exists()
            else []
        )
        matches = current == texts_of(skeleton)
        print(("ok       " if matches else "OUTDATED ") + target.name)
        return matches
    with tempfile.TemporaryDirectory() as folder:
        source = Path(folder) / "skeleton.json"
        source.write_text(
            json.dumps({"type": "excalidraw", "version": 2, "elements": skeleton})
        )
        subprocess.run(
            ["excalidraw", "render", str(source), "--out", str(target)],
            check=True,
            capture_output=True,
        )
    scene = json.loads(target.read_text())
    labels = {cap.label for cap in page.caps}
    for element in scene["elements"]:
        element.pop("index", None)
        if element["type"] == "text" and element["text"] in labels:
            element["link"] = os.path.relpath(NOTE, OUT)
    scene.setdefault("appState", {})["viewBackgroundColor"] = "#ffffff"
    target.write_text(json.dumps(scene, indent=2) + "\n")
    print("wrote    " + target.name)
    return True


def run(builders: list) -> None:
    """Write the drawing of every page, or with `--check` on the command line report the outdated ones.

    `builders` are the functions of the pages file, each returning one `Page`.
    """
    check_only = "--check" in sys.argv
    pages = [build() for build in builders]
    undrawn = sorted({cap.page for cap in read_caps()} - {page.name for page in pages})
    if undrawn:
        raise SystemExit(f"the note has pages with no drawing: {undrawn}")
    OUT.mkdir(parents=True, exist_ok=True)
    results = [write(page, check_only) for page in pages]
    if not all(results):
        raise SystemExit(
            "Run the pages file without --check to regenerate the drawings."
        )
