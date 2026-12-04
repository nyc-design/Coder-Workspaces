# vite-dev recipes, layered on base-dev's. Run them with `just -g <recipe>`.

# Download a shared pen.dev (.pen) template into the current directory (no name lists them)
[group('templates'), no-cd]
pen-template name="": (_shared-asset "pen-templates" name "./" + name)
