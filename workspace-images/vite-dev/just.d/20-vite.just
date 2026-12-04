# vite-dev recipes, layered on base-dev's. Run them with `just -g <recipe>`.

# Download a shared Pencil template into the current directory (no name lists them)
[group('templates'), no-cd]
pencil-template name="": (_shared-asset "pencil-templates" name "./" + name)
