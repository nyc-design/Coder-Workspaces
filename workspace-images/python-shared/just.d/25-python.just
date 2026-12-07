# Sync every package in the current uv workspace
[group('python'), no-cd]
uv-sync:
    uv sync --all-packages
