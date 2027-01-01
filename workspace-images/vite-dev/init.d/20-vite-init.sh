#!/usr/bin/env bash
# Runtime install of Playwright browsers + agent skills. Has to be runtime
# rather than build-time because $HOME is on a persistent volume that mounts
# over the image's /home/coder, hiding anything baked in.
set -eu

log() { printf '[vite-init] %s\n' "$*"; }

# Each Playwright package runs only the Chromium build its own version names,
# so each installed package installs its own browser. `npx <package>@latest`
# is not used, because it installs the build of a newer version than the one in
# the image. Each command returns at once when the build is already there.
if command -v playwright >/dev/null 2>&1; then
    # Used by @playwright/test and the playwright CLI.
    playwright install chromium || log "Could not install Playwright Chromium"

    # Stable path for EXCALIDRAW_BROWSER_PATH (set in the Dockerfile), because
    # Playwright's folder changes with each Chromium build, e.g. chromium-1255.
    chromium="$(ls -d "${PLAYWRIGHT_BROWSERS_PATH:-$HOME/.cache/ms-playwright}"/chromium-*/chrome-linux*/chrome 2>/dev/null | sort -V | tail -1)"
    if [[ -n "$chromium" ]]; then
        mkdir -p "$HOME/.local/bin"
        ln -sfn "$chromium" "$HOME/.local/bin/chromium"
    fi

    # The Playwright MCP runs headless, so it also needs the headless shell of
    # its own Chromium build, such as chromium_headless_shell-1259.
    if command -v playwright-mcp >/dev/null 2>&1; then
        playwright-mcp install-browser chromium || log "Could not install the Playwright MCP browser"
    fi
fi

# `likec4 export png` runs the headless shell of the Playwright version that the
# likec4 package contains, which is usually older than the image's Playwright.
if command -v likec4 >/dev/null 2>&1; then
    likec4_package="$(dirname "$(dirname "$(readlink -f "$(command -v likec4)")")")"
    node "$likec4_package/node_modules/playwright/cli.js" install --only-shell chromium \
        || log "Could not install the browser for likec4 export"
fi

# Playwright CLI skills for Claude Code (token-efficient browser automation).
# Installs into ~/.claude/skills/ — must run from /home/coder so the path is
# resolved correctly.
if command -v playwright-cli >/dev/null 2>&1; then
    log "Installing playwright-cli skills for Claude Code"
    (cd /home/coder && playwright-cli install --skills) 2>/dev/null || true
fi
