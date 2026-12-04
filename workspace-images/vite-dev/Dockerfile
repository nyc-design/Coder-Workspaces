# Extends YOUR base image
FROM ghcr.io/nyc-design/workspace-images/base-dev:latest

USER root

# Xvfb for headed browser runs. Chromium's own system libraries and fonts are
# installed below by `playwright install-deps`, which tracks Playwright's list.
RUN apt-get update -y && apt-get install -y --no-install-recommends xvfb \
 && rm -rf /var/lib/apt/lists/*

# Global Node.js tooling baked into the image. pnpm is already in base-dev.
# Tools here are the ones the editor / CLI invoke directly; project-local
# deps (react, vite plugins, etc.) belong in each project's package.json.
RUN npm install -g \
    typescript \
    @biomejs/biome \
    vitest \
    @playwright/test playwright @playwright/mcp @playwright/cli \
    tailwindcss postcss autoprefixer \
    @pen.dev/cli @open-pencil/cli @_davideast/stitch-mcp \
    codepen-commander \
 && chown -R coder:coder /usr/local/share/npm-global

# System libraries and fonts Chromium needs (needs root, so build time; the
# browser itself is downloaded at workspace start by 20-vite-init.sh). The
# hand-picked list this replaces missed libcups, libxkbcommon, cairo, pango,
# libXfixes and every font, so Chromium could not launch.
RUN playwright install-deps chromium \
 && rm -rf /var/lib/apt/lists/*

# Layered workspace contributions (all optional; source paths exist so COPYs
# stay stable as this image grows).
COPY workspace-images/vite-dev/init.d/                     /usr/local/share/workspace-init.d/
COPY workspace-images/vite-dev/system_prompt_extension.txt /usr/local/share/workspace-prompts/20-vite.txt
COPY workspace-images/vite-dev/extensions.d/               /usr/local/share/workspace-extensions.d/
COPY workspace-images/vite-dev/settings.d/                 /usr/local/share/workspace-settings.d/
COPY workspace-images/vite-dev/skills.d/                   /usr/local/share/workspace-skills.d/
COPY workspace-images/vite-dev/skills-install.d/           /usr/local/share/workspace-skills-install.d/
COPY workspace-images/vite-dev/just.d/                     /usr/local/share/workspace-just.d/
# Workspace MCP servers for Coder Agents, read via CODER_AGENT_EXP_MCP_CONFIG_FILES
# (project-workspace). Playwright MCP returns screenshots as images the model can see.
COPY workspace-images/vite-dev/mcp/                        /usr/local/share/workspace-mcp/
RUN find /usr/local/share/workspace-init.d -type f -name '*.sh' -exec chmod +x {} +

# Default Biome config baked into the image. Settings point at this path so
# any project without its own biome.json picks up the workspace defaults.
COPY workspace-images/vite-dev/biome/biome.json /usr/local/share/biome/biome.json

# Node.js workspace defaults
ENV NPM_CONFIG_UPDATE_NOTIFIER=false
ENV NPM_CONFIG_FUND=false
ENV PNPM_HOME=/home/coder/.local/share/pnpm
ENV PATH=$PNPM_HOME:$PATH
# Playwright browser path and CLI config
ENV PLAYWRIGHT_BROWSERS_PATH=/home/coder/.cache/ms-playwright
ENV PLAYWRIGHT_MCP_CONFIG=/home/coder/.playwright/cli.config.json
ENV PLAYWRIGHT_MCP_OUTPUT_DIR=/home/coder/.playwright-cli
# MCP server configuration for Claude agents
ENV MCP_SERVER_PLAYWRIGHT_PORT=3001
ENV MCP_SERVER_PLAYWRIGHT_HOST=localhost

USER coder

RUN mkdir -p /home/coder/.local/share/pnpm \
 && mkdir -p /home/coder/projects \
 && pnpm config set store-dir /home/coder/.local/share/pnpm/store

# Bake Playwright Chromium into the image so workspaces don't pay the ~150 MB
# download on first start. Runs as coder so the cache lives in $HOME.
RUN npx --yes playwright@latest install chromium
