---
name: excalidraw-library
description: Use ready-made frames and components from the shared Excalidraw library in a drawing, and add, name or remove library items. The library has device and desktop frames, wireframe kits, form controls, charts, dashboard charts, maps, media players, icons and flowchart symbols, and the user sees the same library in the Excalidraw editor. Use when drawing a wireframe, mockup or diagram as an .excalidraw file, and when the user asks to add a library from libraries.excalidraw.com or to change the library.
---

# The shared Excalidraw library

Every workspace shares one library file, `~/.excalidraw/library.excalidrawlib`. The Excalidraw editor shows that file in its Library panel and writes back what the user adds or deletes there. You read and change the same file with `jq`. Placing an item copies its shapes into the drawing, so a drawing never depends on the library afterwards.

The file is `{"libraryItems": [{"id", "name", "elements": [...]}]}`, and `elements` are ordinary Excalidraw elements. An item the user added in the editor has no name, so choose it by `id`.

## Find an item

List the items whose name contains a word, with their id, width and height:

```bash
jq -r --arg word "card" '.libraryItems[] | select((.name // "") | test($word; "i"))
  | [.id, .name, ((.elements | map(.x + .width) | max) - (.elements | map(.x) | min) | round),
     ((.elements | map(.y + .height) | max) - (.elements | map(.y) | min) | round)] | @tsv' \
  ~/.excalidraw/library.excalidrawlib
```

Several items can share a name, such as "Search field", so place those by id. Look at an item before using it, because a name says little about how the item is drawn. Render it and take a screenshot of the PNG with the Playwright MCP:

```bash
jq --arg item "Card" '{type: "excalidraw", version: 2,
  elements: first(.libraryItems[] | select(.id == $item or .name == $item)).elements}' \
  ~/.excalidraw/library.excalidrawlib | excalidraw render - --out /tmp/item.png
```

## Place an item in a drawing

Define this function once in the shell command, then call it for each item. The drawing must exist; an empty one is `{"type":"excalidraw","version":2,"elements":[]}`.

```bash
place() { # place <drawing> <item name or id> <x> <y> [scale]
  jq --slurpfile library ~/.excalidraw/library.excalidrawlib --arg item "$2" --arg tag "-$RANDOM$RANDOM" \
     --argjson x "$3" --argjson y "$4" --argjson scale "${5:-1}" '
    (first($library[0].libraryItems[] | select(.id == $item or .name == $item)).elements) as $elements
    | ($elements | map(.x) | min) as $left | ($elements | map(.y) | min) as $top
    | .elements += ($elements | map(
        .id += $tag
        | .x = $x + (.x - $left) * $scale | .y = $y + (.y - $top) * $scale
        | .width *= $scale | .height *= $scale
        | if .fontSize then .fontSize *= $scale else . end
        | if .points then .points |= map(map(. * $scale)) else . end
        | .groupIds = ((.groupIds // []) | map(. + $tag)) + ["group" + $tag]
        | if .containerId then .containerId += $tag else . end
        | if .frameId then .frameId += $tag else . end
        | if .boundElements then .boundElements |= map(.id += $tag) else . end
        | if .startBinding then .startBinding.elementId += $tag else . end
        | if .endBinding then .endBinding.elementId += $tag else . end
        | del(.index)))
  ' "$1" > "$1.new" && mv "$1.new" "$1"
}
place page.excalidraw "iPhone 8 frame" 0 0 2
place page.excalidraw "Card" 40 80
```

`x` and `y` are the top left corner of the item in the drawing, and `scale` multiplies its size. The `tag` gives every copy its own ids and one group, so the same item can be placed many times and the user can move each copy as one piece.

- Many items carry sample text, such as the device name inside a frame or a title above a component. To leave the text out, add `| map(select(.type != "text"))` after `.elements)` on the filter's first line.
- `excalidraw render skeletons.json --out page.excalidraw` writes a whole file. So write your own shapes first and place library items into the result afterwards.
- Render the drawing and look at it after placing, then run `excalidraw check page.excalidraw`.

## Change the library

Close open drawings first, or ask the user to. An open editor holds its own copy of the library and writes that copy back when the user next changes the library.

Add a library from [libraries.excalidraw.com](https://libraries.excalidraw.com), whose files are at `https://raw.githubusercontent.com/excalidraw/excalidraw-libraries/main/libraries/<owner>/<name>.excalidrawlib`:

```bash
curl -fsSL "<url>" -o /tmp/new.excalidrawlib
jq --slurpfile new /tmp/new.excalidrawlib --arg name "<name>" '
  .libraryItems += ($new[0] | .libraryItems // (.library | to_entries
    | map({id: "\($name)-\(.key + 1)", status: "published", name: "", elements: .value})))
' ~/.excalidraw/library.excalidrawlib > /tmp/library.new && mv /tmp/library.new ~/.excalidraw/library.excalidrawlib
```

An older library file has a `library` list without ids or names, which the command above turns into items. Render each unnamed item, look at it, and name it, because nobody can find an unnamed item:

```bash
jq --arg id "<id>" --arg name "Pricing table" '(.libraryItems[] | select(.id == $id)).name = $name' \
  ~/.excalidraw/library.excalidrawlib > /tmp/library.new && mv /tmp/library.new ~/.excalidraw/library.excalidrawlib
```

Remove an item with `del(.libraryItems[] | select(.id == $id))` in the same way. These changes reach every workspace, so add or remove a library only when the user asks.
