"""Check capability notes: every CAP line parses, and its endpoints agree with the note's "# Endpoints" section.

Run it with the paths of the notes, such as `python3 check_capabilities.py docs/capabilities/*.md`. It prints one
line per problem and exits with status 1 when it found any. It reports a CAP line that TodoForge cannot parse, an
endpoint label that the "# Endpoints" section does not list under the same route, and a listed endpoint that no
CAP line uses. A note without a "# Endpoints" section is only checked for parsing.
"""

import re
import sys
from pathlib import Path

CAP_START = re.compile(r"^- (\[[ xX]\] )?CAP\b")
CAP_LINE = re.compile(r"^- CAP\(([^()]{1,200})\): (\S.*)$")
ENDPOINT_LABEL = re.compile(r"^#(.+): ([A-Z]+ /\S*)$")
DECLARED = re.compile(r"^- \[[ xX]\] ([A-Z]+ /\S*)$")
SUBTAG = re.compile(r"(?<![\w.-])@[\w-]+")


def check(path: Path) -> list[str]:
    """Return the problems of one capability note, each as "path:line: message"."""
    problems = []
    used: set[str] = set()
    declared: set[str] = set()
    route = None
    in_endpoints = False
    lines = path.read_text().splitlines()
    has_endpoints_section = any(line.startswith("# Endpoints") for line in lines)
    for number, line in enumerate(lines, start=1):
        where = f"{path}:{number}: "
        if line.startswith("# Endpoints"):
            in_endpoints = True
        elif in_endpoints and line.startswith("## "):
            route = line[3:].removesuffix(" Route").strip()
        elif in_endpoints and (endpoint := DECLARED.match(line)):
            declared.add(f"{route}: {endpoint.group(1)}")
        if not CAP_START.match(line):
            continue
        cap = CAP_LINE.match(line)
        if not cap:
            problems.append(
                where
                + "TodoForge cannot parse this CAP line (checkbox, parentheses or over 200 characters)"
            )
            continue
        if SUBTAG.search(cap.group(2)):
            problems.append(
                where
                + "the task text has an @word, which TodoForge takes as the subtag"
            )
        labels = [item.strip() for item in cap.group(1).split(",")][1:]
        endpoints = [
            found for label in labels if (found := ENDPOINT_LABEL.match(label))
        ]
        if has_endpoints_section and not endpoints and "#unmapped" not in labels:
            problems.append(
                where + "the line has neither an endpoint label nor #unmapped"
            )
        used.update(f"{found.group(1)}: {found.group(2)}" for found in endpoints)
    if declared:
        problems += [
            f"{path}: endpoint label not listed under # Endpoints: {label}"
            for label in sorted(used - declared)
        ]
        problems += [
            f"{path}: endpoint listed under # Endpoints but used by no CAP line: {label}"
            for label in sorted(declared - used)
        ]
    return problems


if __name__ == "__main__":
    found = [problem for argument in sys.argv[1:] for problem in check(Path(argument))]
    print("\n".join(found) if found else "no problems")
    sys.exit(1 if found else 0)
