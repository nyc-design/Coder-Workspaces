# Shipped Excalidraw libraries

These files are the starting set of the shared Excalidraw library. The image copies them to `/usr/local/share/workspace-excalidraw-libraries`, and `excalidraw-lib seed` adds their items to `~/.excalidraw/library.excalidrawlib` at workspace start. See "Excalidraw library" in `docs/image-notes.md`.

Every file comes from [excalidraw-libraries](https://github.com/excalidraw/excalidraw-libraries), which is MIT licensed, and keeps the name of its upstream file. An item must have a name, because agents choose items by name. Upstream files in the old version 1 format have no names, so their items were named here after looking at them with `excalidraw-lib sheet`.

| File | Upstream | Items | Author |
|---|---|---|---|
| `apple-devices-frames.excalidrawlib` | `franky47/apple-devices-frames` | 13 | François Best |
| `basic-ux-wireframing-elements.excalidrawlib` | `gabrielamacakova/basic-ux-wireframing-elements` | 69 | gabi.macakova |
| `charts.excalidrawlib` | `g-script/charts` | 4 | NicolasGoudry@G.Script |
| `dashboard-charts.excalidrawlib` | `datavizfairy/dashboard-charts` | 49 | datavizfairy |
| `desktop-resolutions.excalidrawlib` | `shinkim/desktop-resolutions` | 4 | Shin Kim |
| `flow-chart-symbols.excalidrawlib` | `finfin/flow-chart-symbols` | 15 | Fin |
| `forms.excalidrawlib` | `g-script/forms` | 26 | NicolasGoudry@G.Script |
| `html-input-elements.excalidrawlib` | `marwinburesch/html-input-elements` | 8 | marwinburesch |
| `icons.excalidrawlib` | `xxxdeveloper/icons` | 65 | xxxDeveloper |
| `lo-fi-wireframing-kit.excalidrawlib` | `spfr/lo-fi-wireframing-kit` | 23 | Aleksandra Lazovic |
| `maps.excalidrawlib` | `swissarmysam/maps` | 4 | swissarmysam |
| `medias.excalidrawlib` | `g-script/medias` | 6 | NicolasGoudry@G.Script |
| `mobile-kit.excalidrawlib` | `excacomp/mobile-kit` | 3 | Sunit Shirke |
| `universal-ui-kit.excalidrawlib` | `manuelernestog/universal-ui-kit` | 22 | Manuel Ernesto Garcia |
| `web-kit.excalidrawlib` | `excacomp/web-kit` | 9 | Sunit Shirke |
| `wireframing-placeholders.excalidrawlib` | `xxxdeveloper/wireframing-placeholders` | 10 | xxxDeveloper |

`dashboard-charts` leaves out the three map items and the credit item of the upstream file, because the maps alone are over 3 MB.

To add a library to the starting set, import the upstream file with `excalidraw-lib import <owner>/<name>` in a workspace and name its items. Then save those items here as one version 2 file, and add a row above. To change only your own library, use the editor's library panel or `excalidraw-lib`, and leave these files alone.
