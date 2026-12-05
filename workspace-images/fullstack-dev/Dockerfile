# Extends vite-dev — inherits all Node.js, npm globals, Playwright, browser deps, ENV vars
FROM ghcr.io/nyc-design/workspace-images/vite-dev:latest

USER root

# Add Python (same script used by python-dev — single source of truth)
COPY workspace-images/python-shared/scripts/install-python.sh /tmp/install-python.sh
RUN chmod +x /tmp/install-python.sh && /tmp/install-python.sh && rm /tmp/install-python.sh

# Python ENV vars (same as python-dev)
ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1
ENV PIP_NO_CACHE_DIR=1
ENV PIP_DISABLE_PIP_VERSION_CHECK=1
ENV UV_CACHE_DIR=/home/coder/.cache/uv

# Shared Python contributions. fullstack-dev extends vite-dev, then layers the
# same Python source used by python-dev (init scripts, prompt extension,
# VS Code manifests, bundled skills, and skills CLI install list).
RUN --mount=type=bind,source=workspace-images,target=/tmp/workspace-images \
    sh /tmp/workspace-images/base-dev/scripts/install-workspace-layer /tmp/workspace-images/python-shared 25-python

# Layered workspace contributions (all optional; the folders exist so the
# install stays stable as this image grows). One RUN keeps them in one layer.
# Use the 30-* prompt prefix so it lands after the Python prompt (25-python).
RUN --mount=type=bind,source=workspace-images,target=/tmp/workspace-images \
    sh /tmp/workspace-images/base-dev/scripts/install-workspace-layer /tmp/workspace-images/fullstack-dev 30-fullstack

USER coder

# Create fullstack-specific directories
RUN mkdir -p /home/coder/projects/fullstack \
 && mkdir -p /home/coder/.cache/pip \
 && mkdir -p /home/coder/.cache/uv
