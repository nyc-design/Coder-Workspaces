#!/usr/bin/env bash
set -eu

log() { printf '[gcp-init] %s\n' "$*"; }

# Project secrets are no longer loaded at startup; `just -g refresh-secrets <project>`
# loads them on demand. This only points gcloud and the SDKs at the default project.
DEFAULT_GCP_PROJECT="coder-nt"

if command -v gcloud >/dev/null 2>&1; then
  log "using default GCP project ${DEFAULT_GCP_PROJECT}"

  # `gcloud config set project` validates the project through the Resource
  # Manager API, so it fails whenever the shared credentials in
  # /home/coder/.config/gcloud need an interactive reauth. The env vars below
  # are what tools actually read, so that failure is only a warning.
  if ! gcloud config set project "${DEFAULT_GCP_PROJECT}" 2>/dev/null; then
    log "WARNING: could not validate project ${DEFAULT_GCP_PROJECT} with gcloud (credentials likely need 'gcloud auth login'); continuing"
  fi
fi

# Make it visible to tools (Gemini, SDKs, etc.)
if ! grep -q "GOOGLE_CLOUD_PROJECT" /home/coder/.bashrc; then
  echo "export GOOGLE_CLOUD_PROJECT=\"${GOOGLE_CLOUD_PROJECT:-${DEFAULT_GCP_PROJECT}}\"" >> /home/coder/.bashrc
fi
