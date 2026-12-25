# Headroom for native Coder Agents

The source of truth is this directory plus `coder-agents-config/mcp-servers.yaml`.
Deploy the single `headroom` service from `docker-compose.snippet.yml` on the host
Docker network shared by Coder and OmniRoute. The VM only pulls the published
image: it does not build images or mount source code.

## Image source and rebuild policy

**`ghcr.io/nyc-design/headroom:latest`** follows agentmemory's packaging pattern:
one derived image, one container, a proxy and a authenticated HTTP MCP bridge. The
Dockerfile extends `ghcr.io/chopratejas/headroom:latest` and copies three small
runtime files. Upstream stopped publishing images after 0.27.0 while PyPI kept
releasing, so the Dockerfile also installs the pinned `headroom-ai` release
(`ARG HEADROOM_VERSION`, currently 0.46.0) with upstream's own image extras. The
Dockerfile changes one line of Headroom, described in "Who answers a retrieval"
below. `check-upstream-releases.yaml` bumps the pin daily from PyPI and dispatches
this image's build. If a new release changes that line, the build fails and the
published `latest` image stays on the previous version until the edit is updated.
`mcp-http-bridge.py` adapts the installed MCP SDK 2.x `MCPServer` to Streamable
HTTP and delegates retrieval to the proxy.

Version 0.27.0 skipped Anthropic `tool_result` content sent as a list of text
blocks. Coder's Anthropic client always sends that shape, so Claude and Alibaba
models got no compression at all; 0.46.0 compresses it.

`.github/workflows/build-headroom.yaml` builds and tests on native AMD64 and
ARM64 runners, publishes per-architecture digests, and merges GHCR `latest` and
`sha-<7-char-commit>` tags. It runs on relevant main-branch changes, manual
dispatch, and weekly (Monday 05:23 UTC) to pick up base-image updates. Pull requests and feature-branch manual dispatches run tests
without publishing; registry login, image pushes, and manifest/retention jobs are
restricted to `main`. Each native
job pulls upstream, tests the built image, and pins its publication build to the
same upstream digest. Tests must pass on both architectures before `latest` is
updated. Scheduled rebuilds can update a SHA tag without a source commit because
the upstream base is floating; use a registry digest for immutable deployment.
Watchtower updates the single service after publication. Roll back by selecting
a retained image digest; retention follows the agentmemory workflow and is short.

`docker-entrypoint.py` starts the upstream `headroom proxy` and bridge as child
process groups. SIGTERM/SIGINT stop both, with a 10-second cleanup deadline and
SIGKILL fallback. Any unexpected child exit (including exit code zero) stops its
sibling and exits nonzero so Compose can restart the whole unit. The Docker
healthcheck probes both proxy `/readyz` and bridge `/healthz`; a running but
unresponsive child makes the container unhealthy. Docker restart policies act on
exit, not health status, so persistent hangs require operational intervention.
The Compose stop grace period is 20 seconds.

## Compression and delegation

The LLM route remains:

```
Coder Agents → llm.tapiavala.com → Headroom :8787 → OmniRoute :20128
```

The Anthropic, OpenAI, Gemini, and Cloud Code upstream environment variables all
point to OmniRoute. Headroom forwards provider credentials; OmniRoute validates
and replaces them for upstream providers. OmniRoute's own compression stays off.

General Headroom compression is enabled. `HEADROOM_EXCLUDE_TOOLS` protects the
native chatd tools `spawn_agent`, `wait_agent`, `message_agent`, `interrupt_agent`,
`list_agents`, `list_subagent_models`, the historical `close_agent` alias, and
Headroom retrieval results. Ordinary `execute` output remains compressible.
These names come from Coder's `coderd/x/chatd/subagent.go` and
`subagent_catalog.go`; chatd uses named function tools, which the upstream
Headroom exclusion path already supports.

The list also protects chatd's read tools `read_memory`, `read_skill` and
`read_skill_file`. The model calls them to get exactly that text, so a
compressed result only forces a `mcp__headroom__headroom_retrieve` turn. For example,
without the exclusion a memory's `body` field reached Codex models as a bare
`<<ccr:...>>` marker, and the model retrieved it every time.

`HEADROOM_SMART_CRUSHER_COMPACTION=false` disables the document compactor.
That path emits opaque string references whose originals are absent from its CCR
store. SmartCrusher sampling still compresses output and stores originals under
working retrieval hashes. Other compression strategies remain enabled.
Experimental tool-result interception is left off.

Use the supported `--no-optimize` CLI flag for a deliberate temporary global
bypass. Do not rely on the old `HEADROOM_DEFAULT_MODE` or `HEADROOM_OPTIMIZE`
settings: the installed proxy CLI does not read them.

## Actual retrieval in Coder Agents

The packaged MCP bridge exposes only `headroom__headroom_retrieve` over
Streamable HTTP at `https://llm.tapiavala.com/mcp`. It forwards retrieval to
`http://127.0.0.1:8787/v1/retrieve`, so it reads the same cache used by compression.
It has no local compression store and no access to workspace files.

The central MCP entry uses slug `mcp`, `enabled: true`, and
`availability: force_on`. Coder names tools `<slug>__<tool>`, so chatd exposes
`mcp__headroom__headroom_retrieve`, a name Headroom recognises as a retrieval
tool. The old `headroom` slug stays in `mcp-servers.yaml` with `enabled: false`,
because the sync never deletes servers.

### Who answers a retrieval

Every retrieval goes through the Headroom MCP tool above, which the agent calls
like any other tool, so the retrieved text is saved in the chat history. The
Headroom proxy only compresses.

Headroom 0.46.0 would otherwise add its own `headroom_retrieve` tool to any request
that does not declare a retrieval tool it recognises. Coder leaves MCP tools out of
a request until the agent searches for them, so Headroom added its tool to Coder's
requests. Headroom then answered the calls itself, inside the proxy, and returned
only Claude's continuation to Coder.

That broke chats on December 25, 2026. When Claude searched the web and called
`headroom_retrieve` in one reply, Coder received the search result without the
search call. Coder refuses to replay such a reply, so the chat stopped with
`provider_tool_guard_postcondition_failed` and could not be retried.

The image prevents this with two changes. `HEADROOM_NO_CCR_RESPONSE_HANDLING=1` is
an upstream setting that stops Headroom from answering retrievals. The Dockerfile
also edits `ccr_inject_tool` in Headroom's `cli/proxy.py`, so the same setting stops
Headroom from adding its tool. Upstream has no setting for that alone:
`HEADROOM_NO_CCR` also removes the markers, and the original text is then lost.

This leaves one dependency. While the MCP tool is deferred, the agent knows its
name only from the "Compressed context" paragraph of
`coder-agents-config/organization-system-prompt.txt`, so keep that paragraph when
trimming the prompt. Coder runs a direct call to a deferred tool and declares the
tool from the next request on. Headroom's proactive expansion is also off, because
it runs only while `ccr_inject_tool` is on.

For `<<ccr:abc123,string,408B>>`, call the tool with `{"hash":"abc123"}`.
An optional `query` searches the original. Missing/expired hashes return a tool
error. The proxy cache is stored at `/data/ccr_store.db` on `headroom-data`; entries
retain the upstream default 30-minute TTL.

Neither port is published directly on the host. Headroom 0.46.0 refuses to bind
`0.0.0.0` without `HEADROOM_PROXY_TOKEN`, a header Coder's providers cannot send,
so the image sets `HEADROOM_ALLOW_UNAUTHENTICATED_BIND=1`. That keeps the 0.27.0
exposure: Traefik is the public boundary and OmniRoute validates API keys.
Traefik routes `/mcp` and its
subpaths to port 8788 with explicit priority 100 and service `headroom-mcp`.
The model-path allowlist router explicitly selects service `headroom` (8787),
priority 10; its provider credential forwarding/authentication is unchanged.

All MCP HTTP methods require `Authorization: Bearer <HEADROOM_MCP_SECRET>`.
The bridge compares credentials in constant time and rejects missing, incorrect,
or duplicate authorization headers before MCP dispatch. Missing/blank secrets
stop the bridge and therefore the container. Only the public host and exact local
health/test hosts are allowed; browser Origin, when supplied, must be
`https://llm.tapiavala.com`. The bridge health endpoint stays internal: the public
MCP router matches only `/mcp` and its subpaths, not `/healthz`.

All external clients are trusted and share one secret and the same CCR store;
this is not tenant isolation. Use TLS and keep the secret out of source control,
logs, and chat. Central Coder MCP uses `auth_type: custom_headers` and the same
bearer secret. Workspace CLI MCP configuration is separate.

### Retrieval bypass audit

The installed Headroom 0.27.0 proxy exposes unauthenticated POST `/v1/retrieve`,
GET `/v1/retrieve/{hash_key}`, GET `/v1/retrieve/stats`, and POST
`/v1/retrieve/tool_call`. Upstream project middleware also strips `/p/<name>` before routing, so blocking
only the literal retrieval prefix is insufficient. Public proxy routing now uses
an anchored model API allowlist, optionally preceded by one `/p/<name>` segment.
It preserves messages/count_tokens/batches, chat completions, responses/Codex,
model discovery, embeddings/moderations, images/audio, Gemini model/batch/cache
APIs, Cloud Code generation, and Bedrock invocation paths. Unknown paths do not
reach the upstream catch-all or its prefix-normalization middleware.

The host-wide fallback router (priority 1) rewrites every unmatched request to
`/public-denied` on the bridge, returning 404. Model traffic uses priority 10;
authenticated MCP uses priority 100. This deterministically denies direct,
project-prefixed, and future unknown sensitive endpoints. Public dashboard,
statistics, metrics, health/admin/debug, compression, feedback, and telemetry
routes are intentionally no longer available; use trusted internal access for
operations. Localhost REST retrieval remains available to the bridge. LLM auth
semantics are unchanged. Do not add alternate public catch-all proxy routers or
publish port 8787 directly. New model endpoint families require allowlist review.

### Secret provisioning prerequisite (operator action)

Before deploying or syncing central config, provision a strong random
`HEADROOM_MCP_SECRET` in GCP Secret Manager project `coder-nt`, grant the existing
sync service account permission to read it, and provide the same value to the
host Compose environment through the host's secret-management mechanism.
The update workflow maps `HEADROOM_MCP_SECRET:coder-nt/HEADROOM_MCP_SECRET`,
matching agentmemory's convention. Compose fails interpolation if it is unset
or empty; the runtime independently fails closed. Rotate the host and client
values together and recreate the container/sync central config. This change does
not provision live secrets or deploy anything.

## Deployment and validation

1. Publish the derived image through **Build & Push headroom** before deployment.
2. Apply the one-service Compose snippet and recreate `headroom`. Remove the old
   `headroom-mcp` service/container from the previous deployment (for example,
   `docker compose up -d --remove-orphans headroom` with the complete host config).
   Keep the existing `headroom-data` volume.
3. Sync the central MCP entry using the existing **Update Coder Agents central
   config** workflow and its normal configuration sync.
4. Refresh the chat's MCP connections or start a new chat if an existing session
   retains its old tool inventory.

Run `bash host-services/headroom/test.sh` from the repo root. It builds the derived
image from an explicitly pulled upstream digest and tests the packaged supervisor
and adapter with a mock
model endpoint. No real model API calls are made. Set `HEADROOM_SKIP_BUILD=1`
and optionally `HEADROOM_TEST_IMAGE=<tag>` to retest an already built image.
Tests cover every tool named in `HEADROOM_EXCLUDE_TOOLS`, streaming/nonstreaming reports,
ordinary `execute` compression, HTTP MCP retrieval/query/missing-hash errors,
invalid arguments, and preservation of retrieved results on the next request. They
also check that Headroom adds no tool while the MCP tool is deferred, and that a web
search and a retrieval in one Claude reply reach the client unchanged.
Container tests exercise the real image PID 1 and healthcheck: SIGTERM, SIGINT,
either child killed, and either HTTP process suspended. Test containers are
removed automatically; local tests do not publish images or change deployment.

Local validation covers the host's native architecture. The workflow provides
the other architecture's native tests; GHCR publication, host networking,
Watchtower, and a real Coder chat still require deployment validation.

### Recorded local result

On December 16, 2026, the native ARM64 image passed the full suite with
Headroom 0.46.0 and MCP SDK 2.3.0, including the Anthropic list-form
compression and no-phantom-tool checks.

On September 10, 2026, the native ARM64 derived image passed the full suite with
Headroom 0.27.0 and MCP SDK 1.28.0. Ordinary output shrank from 84,290 to 2,569
bytes and recovered exactly through MCP. All six lifecycle cases passed.
AMD64 execution and GitHub Actions publication were not run locally.

Authentication regression tests also cover absent/wrong bearer on GET, POST,
DELETE, OPTIONS across initialize/list/call, public-deny backend REST paths, and
missing-secret container failure. Traefik label invariants are statically checked;
real deployed ingress remains an operator validation step.
