# Upstream stopped publishing images after 0.27.0, so this image keeps the upstream
# image as its base (Python, system packages, models) and installs the pinned PyPI
# release over it with upstream's own extras. check-upstream-releases.yaml bumps the pin.
ARG HEADROOM_IMAGE=ghcr.io/chopratejas/headroom:latest
FROM ${HEADROOM_IMAGE}
ARG HEADROOM_VERSION=0.46.0
RUN pip install --no-cache-dir "headroom-ai[proxy,code,bedrock,redis]==${HEADROOM_VERSION}" \
 && headroom --version | grep -F "${HEADROOM_VERSION}"
COPY docker-entrypoint.py mcp-http-bridge.py healthcheck.py /opt/headroom/
# 0.46 refuses a 0.0.0.0 bind without HEADROOM_PROXY_TOKEN. No port is published;
# Traefik's model-path allowlist and default-deny router are the public boundary,
# and OmniRoute validates the forwarded API key, as with 0.27.0.
ENV HEADROOM_ALLOW_UNAUTHENTICATED_BIND=1
EXPOSE 8787 8788
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD ["python", "/opt/headroom/healthcheck.py"]
ENTRYPOINT ["python", "/opt/headroom/docker-entrypoint.py"]
CMD ["--host", "0.0.0.0", "--port", "8787"]
