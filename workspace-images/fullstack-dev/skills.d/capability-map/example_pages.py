"""Example pages file for wireframe_kit.py. Copy it into the project and replace the pages with its own."""

from pathlib import Path

from wireframe_kit import Calls as c
from wireframe_kit import Hint as h
from wireframe_kit import Page, run, setup

REPO = Path(__file__).resolve().parent.parent
setup(
    # The capability note of the service the web app calls. A V-NOC note lives under .vnoc/nodes/.
    note=next(REPO.glob(".vnoc/nodes/*/*/client-api-capabilities.md")),
    out=REPO / ".excalidraw/mobile",
    tabs=["Library", "Search", "Sessions", "Settings"],
)


def library_page() -> Page:
    # The first argument is the consumer of the page's CAP lines, exactly as written in the note.
    page = Page("Library Page", "library-page")
    a = page.screen("Library", "Library")
    # Before endpoints exist, a callout picks its CAP line by part of the line's text.
    a.input("Search library", [c("list and search games")])
    a.chips(["All", "SNES", "PS2"], "All")
    a.grid(3, [h("Tap a game to open the Game Details Page")])
    b = page.screen("Selecting games to delete", "Library")
    b.text("2 selected")
    b.grid(2)
    # Once the line has an endpoint, the callout can name the endpoint instead.
    b.buttons(
        ["Delete selected", "Cancel"],
        [c("DELETE /library/{game_id}")],
        primary="Delete selected",
    )
    return page


def save_slot_modal() -> Page:
    page = Page("Save Slot Modal", "save-slot-modal")
    # `sheet` draws the screen as a modal sheet over a greyed-out page.
    a = page.screen("Sheet over the Game Details Page", "Library", sheet="Save slot")
    # `only` splits the CAP lines of one endpoint between the elements they belong to.
    a.row(
        "Slot 1",
        "Not checked out",
        ["Rename"],
        [c("GET /save-slots/{slot_id}", "details"), c("rename a save slot")],
    )
    a.heading("Versions", [c("GET /save-slots/{slot_id}", "versions")])
    a.row("v12 - current", "20 Dec", ["Pin"], [c("pin / unpin")])
    return page


if __name__ == "__main__":
    run([library_page, save_slot_modal])
