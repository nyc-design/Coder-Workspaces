# Extends YOUR base image
FROM ghcr.io/nyc-design/workspace-images/base-dev:latest

USER root

# Python development tools (shared script — single source of truth)
COPY workspace-images/python-shared/scripts/install-python.sh /tmp/install-python.sh
RUN chmod +x /tmp/install-python.sh && /tmp/install-python.sh && rm /tmp/install-python.sh

# Shared Python contributions. Keep Python-specific scripts/manifests here so
# python-dev and fullstack-dev both consume the same source without relying on
# Docker inheritance (fullstack extends vite-dev, then adds Python).
RUN --mount=type=bind,source=workspace-images,target=/tmp/workspace-images \
    sh /tmp/workspace-images/base-dev/scripts/install-workspace-layer /tmp/workspace-images/python-shared 20-python

# Layered workspace contributions (all optional; the folders exist so the
# install stays stable as this image grows). One RUN keeps them in one layer.
RUN --mount=type=bind,source=workspace-images,target=/tmp/workspace-images \
    sh /tmp/workspace-images/base-dev/scripts/install-workspace-layer /tmp/workspace-images/python-dev 21-python-dev

# Set Python environment variables
ENV PYTHONUNBUFFERED=1
ENV PYTHONDONTWRITEBYTECODE=1
ENV PIP_NO_CACHE_DIR=1
ENV PIP_DISABLE_PIP_VERSION_CHECK=1
ENV UV_CACHE_DIR=/home/coder/.cache/uv

USER coder

# Common cache directories
RUN mkdir -p /home/coder/.cache/pip /home/coder/.cache/uv
