# Ubuntu 24.04 (noble). The undated `ubuntu-<date>` tags moved to 26.04, so stay
# on the noble series explicitly until the images are validated on 26.04.
FROM codercom/enterprise-base:ubuntu-noble-20260803
ARG DEBIAN_FRONTEND=noninteractive

USER root

# Core deps + Python + build tools
# bubblewrap + uidmap are required by Codex's sandboxed exec (newuidmap/newgidmap).
RUN apt-get update -y && apt-get install -y --no-install-recommends \
    ca-certificates curl git git-lfs bash-completion \
    python3 python3-pip python3-venv build-essential \
    tree ripgrep fd-find jq \
    bubblewrap uidmap \
    pre-commit httpie direnv \
 && git lfs install --system --skip-repo \
 && rm -rf /var/lib/apt/lists/*

# Google Cloud CLI (modern method + single RUN per Google's Docker tip)
RUN echo "deb [signed-by=/usr/share/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
      | tee -a /etc/apt/sources.list.d/google-cloud-sdk.list \
 && curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg \
      | gpg --dearmor -o /usr/share/keyrings/cloud.google.gpg \
 && apt-get update -y \
 && apt-get install -y --no-install-recommends google-cloud-cli \
     google-cloud-cli-gke-gcloud-auth-plugin kubectl \
     google-cloud-cli-skaffold google-cloud-cli-minikube \
 && rm -rf /var/lib/apt/lists/*

# GitHub CLI
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
      -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
      > /etc/apt/sources.list.d/github-cli.list \
 && apt-get update -y && apt-get install -y --no-install-recommends gh \
 && rm -rf /var/lib/apt/lists/*

# Node.js 22 + pnpm (Qwen Code requires Node >=22)
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
 && apt-get update -y && apt-get install -y --no-install-recommends nodejs \
 && rm -rf /var/lib/apt/lists/*

# Shared global npm install location (single path for image + runtime installs)
ENV NPM_CONFIG_PREFIX=/usr/local/share/npm-global
ENV PATH=/usr/local/share/npm-global/bin:$PATH
RUN install -d -m 0775 -o coder -g coder /usr/local/share/npm-global

# AI coding CLIs + docs/tooling ecosystem
RUN npm install -g pnpm @openai/codex @qwen-code/qwen-code@0.27.2 @anthropic-ai/claude-code @google/gemini-cli likec4 skills tree-sitter-cli gitnexus @samuelfaj/distill ctx7 \
 && chown -R coder:coder /usr/local/share/npm-global

# Subscription tooling: no credentials or user state in image layers.
# The CodexBar provider config is the host dashboard's; Alibaba needs its region.
COPY workspace-images/base-dev/scripts/install-bailian.sh workspace-images/base-dev/scripts/install-codexbar.sh host-services/codexbar/config.json /tmp/subscription-tooling/
RUN bash /tmp/subscription-tooling/install-bailian.sh && bash /tmp/subscription-tooling/install-codexbar.sh \
 && install -D -m 0644 /tmp/subscription-tooling/config.json /etc/codexbar/config.json \
 && qwen --version \
 && chown -R coder:coder /usr/local/share/npm-global \
 && rm -r /tmp/subscription-tooling
ENV ARCHIFY_UPDATE_CHECK_DISABLED=1 \
    CODEXBAR_CONFIG=/etc/codexbar/config.json

# RTK (Reducer ToolKit) — LLM context optimizer via command output reduction
# Install to /usr/local/bin for system-wide availability across all agents
RUN ARCH=$(uname -m) \
 && if [ "$ARCH" = "x86_64" ]; then \
      RTK_ASSETS="rtk-x86_64-unknown-linux-musl.tar.gz rtk-x86_64-unknown-linux-gnu.tar.gz"; \
    elif [ "$ARCH" = "aarch64" ]; then \
      RTK_ASSETS="rtk-aarch64-unknown-linux-gnu.tar.gz rtk-aarch64-unknown-linux-musl.tar.gz"; \
    else \
      echo "Unsupported architecture for RTK: $ARCH" >&2; \
      exit 1; \
    fi \
 && for asset in $RTK_ASSETS; do \
      url="https://github.com/rtk-ai/rtk/releases/latest/download/${asset}"; \
      if curl -fsI "$url" >/dev/null; then \
        RTK_URL="$url"; \
        break; \
      fi; \
    done \
 && test -n "${RTK_URL:-}" \
 && curl -fsSL "$RTK_URL" | tar xz -C /usr/local/bin/ \
 && chmod +x /usr/local/bin/rtk

# just (command runner) + just-lsp (language server for VS Code)
# The version comes from the releases/latest redirect, not api.github.com:
# the unauthenticated API is rate limited per runner IP, which failed builds.
RUN JUST_VERSION=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/casey/just/releases/latest" | sed 's#.*/##') \
 && ARCH=$(uname -m) \
 && curl -Lo just.tar.gz "https://github.com/casey/just/releases/download/${JUST_VERSION}/just-${JUST_VERSION}-${ARCH}-unknown-linux-musl.tar.gz" \
 && tar xf just.tar.gz just \
 && install just -D -t /usr/local/bin/ \
 && rm just just.tar.gz \
 && JUSTLSP_VERSION=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/terror/just-lsp/releases/latest" | sed 's#.*/##') \
 && curl -Lo just-lsp.tar.gz "https://github.com/terror/just-lsp/releases/download/${JUSTLSP_VERSION}/just-lsp-${JUSTLSP_VERSION}-${ARCH}-unknown-linux-musl.tar.gz" \
 && tar xf just-lsp.tar.gz ./just-lsp \
 && install just-lsp -D -t /usr/local/bin/ \
 && rm just-lsp just-lsp.tar.gz

# V-NOC CLI: `vnoc` and the `vnoc-driver-*` programs it looks for beside itself, as upstream's install.sh places them.
# The archive comes from this repo's newest vnoc.vnoc release (extensions/vnoc.vnoc), because upstream publishes
# no linux-arm64 build. The tag is read with git, not api.github.com, which is rate limited on runners.
# Backlog.md CLI: `backlog`, from this repo's newest backlog.md release (extensions/backlog.md), whose patch lets
# `backlog browser` answer through the workspace's Coder link.
RUN ARCH=$(uname -m) \
 && case "$ARCH" in x86_64) TARGET=linux-x64 ;; aarch64) TARGET=linux-arm64 ;; *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;; esac \
 && newest_tag() { git ls-remote --tags --refs https://github.com/nyc-design/Coder-Workspaces.git "$1-v*" | sed 's#.*refs/tags/##' | sort -V | tail -n 1; } \
 && VNOC_TAG=$(newest_tag vnoc.vnoc) && test -n "$VNOC_TAG" \
 && curl -fsSL "https://github.com/nyc-design/Coder-Workspaces/releases/download/${VNOC_TAG}/vnoc-cli-${TARGET}.tar.gz" \
      | tar -xz -C /usr/local/bin --wildcards vnoc 'vnoc-driver-*' \
 && vnoc --version \
 && BACKLOG_TAG=$(newest_tag backlog.md) && test -n "$BACKLOG_TAG" \
 && curl -fsSL "https://github.com/nyc-design/Coder-Workspaces/releases/download/${BACKLOG_TAG}/backlog.md-${BACKLOG_TAG#backlog.md-v}-${TARGET}.tar.gz" \
      | tar -xz -C /usr/local/bin backlog \
 && backlog --version

# code-server — OpenVSX-based browser editor served on the code-server Coder app.
# Intentionally unpinned: install.sh resolves the latest stable release at
# build time so new workspaces track upstream code-server.
ENV CODE_SERVER_PREFIX=/opt/code-server
RUN curl -fsSL https://code-server.dev/install.sh \
      | sh -s -- --method=standalone --prefix="${CODE_SERVER_PREFIX}" \
 && ln -sf "${CODE_SERVER_PREFIX}/bin/code-server" /usr/local/bin/code-server \
 && chown -R coder:coder "${CODE_SERVER_PREFIX}"

# vscode-web — Microsoft VS Code server bundle, used by the vscode-web Coder app.
ENV VSCODE_WEB_PREFIX=/opt/vscode-web
RUN ARCH=$(uname -m) \
 && case "$ARCH" in x86_64) ARCH=x64 ;; aarch64) ARCH=arm64 ;; *) echo "Unsupported arch $ARCH" >&2; exit 1 ;; esac \
 && HASH=$(curl -fsSL "https://update.code.visualstudio.com/api/commits/stable/server-linux-${ARCH}-web" | cut -d '"' -f 2) \
 && test -n "$HASH" \
 && mkdir -p "${VSCODE_WEB_PREFIX}" \
 && curl -fsSL "https://vscode.download.prss.microsoft.com/dbazure/download/stable/${HASH}/vscode-server-linux-${ARCH}-web.tar.gz" \
      | tar -xz -C "${VSCODE_WEB_PREFIX}" --strip-components 1 \
 && ln -sf "${VSCODE_WEB_PREFIX}/bin/code-server" /usr/local/bin/vscode-web \
 && chown -R coder:coder "${VSCODE_WEB_PREFIX}"

USER coder
RUN git config --global credential.helper "store --file=/home/coder/.git-credentials" \
 && gh config set git_protocol https || true

USER root
# Base workspace contributions, installed the same way child images add theirs
# (one layer): system_prompt.txt becomes workspace-prompts/00-base.txt, which
# 11-agent-prompts.sh concatenates with the child prompts into ~/.coder/AGENTS.md;
# init.d, extensions.d, settings.d, skills.d, skills-install.d, just.d and mcp.d
# go to the matching /usr/local/share/workspace-*.d dirs. Child images stack on
# those paths. 13-agent-skills.sh rebuilds ~/.agents/skills from the skills dirs
# on every start; skills that need no workspace live in coder-agents-config/skills/.
RUN --mount=type=bind,source=workspace-images,target=/tmp/workspace-images \
    sh /tmp/workspace-images/base-dev/scripts/install-workspace-layer /tmp/workspace-images/base-dev 00-base

# OpenTofu, copied from its official minimal image as OpenTofu's Docker docs describe.
# Unpinned like the other CLIs here: the weekly no-cache rebuild picks up new 1.x releases.
COPY --from=ghcr.io/opentofu/opentofu:1-minimal /usr/local/bin/tofu /usr/local/bin/tofu
RUN tofu version
COPY workspace-images/base-dev/continue.d/ /usr/local/share/workspace-continue.d/

COPY workspace-images/base-dev/scripts/run-workspace-inits /usr/local/bin/run-workspace-inits
RUN chmod +x /usr/local/bin/run-workspace-inits
# The shared Excalidraw library: excalidraw-lib lists and places its items, and
# 15-excalidraw-library.sh adds these shipped libraries to it at workspace start.
COPY --chmod=755 workspace-images/base-dev/scripts/excalidraw-lib /usr/local/bin/excalidraw-lib
COPY workspace-images/base-dev/excalidraw-libraries/ /usr/local/share/workspace-excalidraw-libraries/

USER coder
