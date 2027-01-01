"""Check capability notes: every CAP line parses, and its endpoint agrees with the notes' "# Endpoints" sections.

Run it with the paths of all notes, such as `python3 check_capabilities.py docs/capabilities/*.md`. It prints one
line per problem and exits with status 1 when it found any. For each note it reports:

- a CAP line that TodoForge cannot parse, or that has more than one endpoint label;
- an endpoint label that "# Endpoints" does not list under the same route, and a listed endpoint no CAP line uses;
- a "calls" line that does not parse, or that names an endpoint none of the other notes lists;
- in the Client API's note, an endpoint without a "calls" line. That note is the one with "Wireframe:" lines.

A note without an "# Endpoints" section is only checked for parsing. With a single note, the endpoints its "calls"
lines name are not looked up.
"""

import re
import sys
from pathlib import Path

CAP_START = re.compile(r"^- (\[[ xX]\] )?CAP\b")
CAP_LINE = re.compile(r"^- CAP\(([^()]{1,200})\): (\S.*)$")
ENDPOINT_LABEL = re.compile(r"^#(.+: [A-Z]+ /\S*)$")
DECLARED = re.compile(r"^- \[[ xX]\] ([A-Z]+ /\S*)$")
CALLS_START = re.compile(r"^\s+- calls\b")
CALLS_LINE = re.compile(r"^\s+- calls (?:nothing|[^,]+, (.+: [A-Z]+ /\S*))$")
SUBTAG = re.compile(r"(?<![\w.-])@[\w-]+")


def read_endpoints(lines: list[str]) -> dict[str, list[tuple[int, str]]]:
    """Return the endpoints of a note's "# Endpoints" section, each with the number and text of its "calls" lines.

    `lines` is the whole note. A key is written like an endpoint label, such as "Saves: POST /slots".
    """
    endpoints: dict[str, list[tuple[int, str]]] = {}
    in_endpoints = False
    route = endpoint = None
    for number, line in enumerate(lines, start=1):
        if line.startswith("# "):
            in_endpoints = line.startswith("# Endpoints")
        elif in_endpoints and line.startswith("## "):
            route, endpoint = line[3:].removesuffix(" Route").strip(), None
        elif in_endpoints and (declared := DECLARED.match(line)):
            endpoint = f"{route}: {declared.group(1)}"
            endpoints[endpoint] = []
        elif endpoint and CALLS_START.match(line):
            endpoints[endpoint].append((number, line.rstrip()))
    return endpoints


def check(path: Path, listed_elsewhere: set[str] | None) -> list[str]:
    """Return the problems of one capability note, each starting with its path.

    `listed_elsewhere` has the endpoints of the other notes, which "calls" lines may name. None skips that check.
    """
    problems = []
    lines = path.read_text().splitlines()
    endpoints = read_endpoints(lines)
    has_endpoints_section = any(line.startswith("# Endpoints") for line in lines)
    used: set[str] = set()
    for number, line in enumerate(lines, start=1):
        where = f"{path}:{number}: "
        if not CAP_START.match(line):
            continue
        cap = CAP_LINE.match(line)
        if not cap:
            problems.append(
                where + "TodoForge cannot parse this CAP line (checkbox, parentheses or over 200 characters)"
            )
            continue
        if SUBTAG.search(cap.group(2)):
            problems.append(where + "the task text has an @word, which TodoForge takes as the subtag")
        labels = [item.strip() for item in cap.group(1).split(",")][1:]
        named = [found.group(1) for label in labels if (found := ENDPOINT_LABEL.match(label))]
        if len(named) > 1:
            problems.append(where + "the line has several endpoint labels; write one line per endpoint")
        if has_endpoints_section and not named and "#unmapped" not in labels:
            problems.append(where + "the line has neither an endpoint label nor #unmapped")
        used.update(named)
    if not endpoints:
        return problems
    problems += [
        f"{path}: endpoint label not listed under # Endpoints: {label}" for label in sorted(used - endpoints.keys())
    ]
    problems += [
        f"{path}: endpoint listed under # Endpoints but used by no CAP line: {label}"
        for label in sorted(endpoints.keys() - used)
    ]
    is_client_api = any(line.startswith("Wireframe:") for line in lines)
    for endpoint, calls in endpoints.items():
        if is_client_api and not calls:
            problems.append(f'{path}: endpoint without a "calls" line: {endpoint}')
        for number, line in calls:
            call = CALLS_LINE.match(line)
            if not call:
                expected = '"- calls <Service>, <Route>: <METHOD /path>" or "- calls nothing"'
                problems.append(f"{path}:{number}: write {expected}")
            elif call.group(1) and listed_elsewhere is not None and call.group(1) not in listed_elsewhere:
                problems.append(f"{path}:{number}: no other note lists the called endpoint: {call.group(1)}")
    return problems


def main() -> None:
    paths = [Path(argument) for argument in sys.argv[1:]]
    listed = {path: set(read_endpoints(path.read_text().splitlines())) for path in paths}
    problems = []
    for path in paths:
        others = [labels for other, labels in listed.items() if other != path]
        problems += check(path, set().union(*others) if others else None)
    print("\n".join(problems) if problems else "no problems")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
