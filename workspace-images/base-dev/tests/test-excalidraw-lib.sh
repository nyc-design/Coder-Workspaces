#!/usr/bin/env bash
# excalidraw-lib: seeding the shared library from the shipped libraries, and the
# commands that need no browser (list, place, import, rename, remove).
set -euo pipefail

readonly repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
readonly tool="$repo_root/workspace-images/base-dev/scripts/excalidraw-lib"
readonly shipped="$repo_root/workspace-images/base-dev/excalidraw-libraries"
readonly T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

export EXCALIDRAW_LIBRARY="$T/home/library.excalidrawlib" EXCALIDRAW_SEED_DIR="$shipped"
failures=0
chk() {
  if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; failures=$((failures + 1)); fi
}
count() { python3 "$tool" list 2> /dev/null | grep -c . || true; }

shipped_count="$(python3 - "$shipped" <<'PY'
import json, pathlib, sys
files = sorted(pathlib.Path(sys.argv[1]).glob("*.excalidrawlib"))
items = [item for file in files for item in json.loads(file.read_text())["libraryItems"]]
assert all(item.get("name", "").strip() for item in items), "a shipped item has no name"
assert len({item["id"] for item in items}) == len(items), "two shipped items share an id"
print(len(items))
PY
)"
chk "every shipped item has a name and its own id" '[[ "$shipped_count" -gt 0 ]]'

python3 "$tool" seed > /dev/null
chk "seed adds every shipped item" '[[ "$(count)" == "$shipped_count" ]]'

python3 "$tool" remove "Rich text toolbar" > /dev/null
python3 "$tool" seed > /dev/null
chk "seed does not add a deleted item again" '[[ "$(count)" == "$((shipped_count - 1))" ]]'

# An item the user added, in the form the editor writes it: no name.
python3 - <<'PY'
import json, os, pathlib
path = pathlib.Path(os.environ["EXCALIDRAW_LIBRARY"])
library = json.loads(path.read_text())
element = {"type": "rectangle", "id": "mine", "x": 5, "y": 5, "width": 40, "height": 20, "groupIds": []}
library["libraryItems"].append({"id": "user-item", "status": "unpublished", "elements": [element]})
path.write_text(json.dumps(library))
PY
python3 "$tool" seed > /dev/null
chk "seed keeps an item the user added" 'grep -q "added by a user.*user-item" <<< "$(python3 "$tool" list 2> /dev/null)"'
python3 "$tool" rename user-item "My box"
chk "rename names an item" 'grep -q "My box" <<< "$(python3 "$tool" list --search "my box" 2> /dev/null)"'

python3 "$tool" place "$T/drawing.excalidraw" "Button (plain)" --x 100 --y 200 --width 300 > "$T/placed.json"
python3 "$tool" place "$T/drawing.excalidraw" "Button (plain)" --x 100 --y 400 > /dev/null
chk "place puts an item at the position and width asked for, twice without shared ids" 'python3 - "$T/drawing.excalidraw" "$T/placed.json" <<PY
import json, sys
elements = json.load(open(sys.argv[1]))["elements"]
placed = json.load(open(sys.argv[2]))
ids = [element["id"] for element in elements]
first = [element for element in elements if placed["group"] in element["groupIds"]]
left = min(element["x"] for element in first)
right = max(element["x"] + element["width"] for element in first)
assert len(ids) == len(set(ids)) and len(first) * 2 == len(elements)
assert abs(left - 100) < 0.01 and abs(right - left - 300) < 0.01, (left, right)
assert min(element["y"] for element in first) == 200
PY'

chk "an ambiguous name is refused with the choices" '! python3 "$tool" place "$T/drawing.excalidraw" "Search field" > /dev/null 2> "$T/error" && grep -q -- "--library" "$T/error"'
chk "--library chooses between items of the same name" 'python3 "$tool" place "$T/drawing.excalidraw" "Search field" --library lo-fi-wireframing-kit > /dev/null'

python3 "$tool" place "$T/frame.excalidraw" "iPhone 8 frame" --drop-text > /dev/null
chk "--drop-text leaves out the text of an item" '! grep -q "\"type\": \"text\"" "$T/frame.excalidraw" && grep -q "\"type\": \"rectangle\"" "$T/frame.excalidraw"'

# A version 1 library: a list of element lists, without ids or names.
echo '{"type":"excalidrawlib","version":1,"library":[[{"type":"ellipse","id":"a","x":0,"y":0,"width":9,"height":9}]]}' > "$T/old-kit.excalidrawlib"
before="$(count)"
python3 "$tool" import "$T/old-kit.excalidrawlib" > /dev/null
python3 "$tool" import "$T/old-kit.excalidrawlib" > /dev/null
chk "import adds the items of a version 1 library once" '[[ "$(count)" == "$((before + 1))" ]] && grep -q "old-kit-1" <<< "$(python3 "$tool" list 2> /dev/null)"'

if [[ "$failures" -gt 0 ]]; then
  echo "$failures excalidraw-lib test(s) failed."
  exit 1
fi
echo "All excalidraw-lib tests passed."
