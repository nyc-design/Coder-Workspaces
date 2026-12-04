#!/usr/bin/env bash
set -eu

log() { printf '[gcp-init] %s\n' "$*"; }

# --- Default GCP project when none provided (no secrets) ---
if command -v gcloud >/dev/null 2>&1; then
  if [[ -z "${CODER_GCP_PROJECT:-}" ]]; then
    DEFAULT_GCP_PROJECT="coder-nt"
    log "no CODER_GCP_PROJECT specified; using default GCP project ${DEFAULT_GCP_PROJECT}"

    # `gcloud config set project` validates the project through the Resource
    # Manager API, so it fails whenever the shared credentials in
    # /home/coder/.config/gcloud need an interactive reauth. That must not abort
    # the rest of this script (which loads the project secrets), and the
    # env vars below are what tools actually read.
    if ! gcloud config set project "${DEFAULT_GCP_PROJECT}" 2>/dev/null; then
      log "WARNING: could not validate project ${DEFAULT_GCP_PROJECT} with gcloud (credentials likely need 'gcloud auth login'); continuing"
    fi

    # Make it visible to tools (Gemini, SDKs, etc.)
    export GOOGLE_CLOUD_PROJECT="${DEFAULT_GCP_PROJECT}"
    if ! grep -q "GOOGLE_CLOUD_PROJECT" /home/coder/.bashrc; then
      echo "export GOOGLE_CLOUD_PROJECT=\"${DEFAULT_GCP_PROJECT}\"" >> /home/coder/.bashrc
    fi
  fi
fi

# --- GCP Secrets Integration ---
if [[ -n "${CODER_GCP_PROJECT:-}" ]]; then
  log "configuring GCP secrets for project: ${CODER_GCP_PROJECT}"
  export GOOGLE_CLOUD_PROJECT="${CODER_GCP_PROJECT}"
  if ! grep -q "GOOGLE_CLOUD_PROJECT" /home/coder/.bashrc; then
    echo "export GOOGLE_CLOUD_PROJECT=\"${CODER_GCP_PROJECT}\"" >> /home/coder/.bashrc
  fi
  # Same recipe as `just -g refresh-secrets`, read straight from the image because
  # 14-global-justfile.sh has not written the global justfile yet.
  just --justfile /usr/local/share/workspace-just.d/10-base.just refresh-secrets
else
  log "no GCP project specified; skipping secrets setup"
fi
