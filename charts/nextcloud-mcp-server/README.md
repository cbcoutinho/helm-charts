# Nextcloud MCP Server Helm Chart

This Helm chart deploys the Nextcloud MCP (Model Context Protocol) Server on a Kubernetes cluster, enabling AI assistants to interact with your Nextcloud instance.

## Prerequisites

- Kubernetes 1.19+
- Helm 3.0+
- A running Nextcloud instance (accessible from the Kubernetes cluster)
- Nextcloud credentials (username/password for basic auth OR OAuth client for OAuth mode)

## Installation

### Quick Start with Basic Authentication

```bash
# Add the Helm repository
helm repo add nextcloud-mcp https://cbcoutinho.github.io/nextcloud-mcp-server
helm repo update

# Install with basic auth (recommended for most users)
helm install nextcloud-mcp nextcloud-mcp/nextcloud-mcp-server \
  --set nextcloud.host=https://cloud.example.com \
  --set auth.basic.username=myuser \
  --set auth.basic.password=mypassword
```

### Using a values file

Create a `custom-values.yaml` file:

```yaml
nextcloud:
  host: https://cloud.example.com

auth:
  mode: basic
  basic:
    username: myuser
    password: mypassword

resources:
  limits:
    cpu: 1000m
    memory: 512Mi
  requests:
    cpu: 100m
    memory: 128Mi
```

Install with your custom values:

```bash
helm install nextcloud-mcp nextcloud-mcp/nextcloud-mcp-server -f custom-values.yaml
```

### OAuth Authentication Mode (Experimental)

**Warning:** OAuth mode is experimental and requires patches to the Nextcloud `user_oidc` app. See the [Authentication Guide](https://github.com/cbcoutinho/nextcloud-mcp-server#authentication) for details.

```yaml
nextcloud:
  host: https://cloud.example.com
  mcpServerUrl: https://mcp.example.com
  publicIssuerUrl: https://cloud.example.com

auth:
  mode: oauth
  oauth:
    # Optional: provide pre-registered client credentials
    # If not provided, will use Dynamic Client Registration
    clientId: "your-client-id"
    clientSecret: "your-client-secret"

ingress:
  enabled: true
  className: nginx
  hosts:
    - host: mcp.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: nextcloud-mcp-tls
      hosts:
        - mcp.example.com
```

## Configuration

### Key Configuration Parameters

#### Nextcloud Connection

| Parameter | Description | Default |
|-----------|-------------|---------|
| `nextcloud.host` | URL of your Nextcloud instance (required) | `""` |
| `nextcloud.mcpServerUrl` | MCP server URL for OAuth callbacks (OAuth only, optional) | Smart default* |
| `nextcloud.publicIssuerUrl` | Public URL for browser-accessible OAuth authorization endpoint (OAuth only, optional) | Smart default** |
| `nextcloud.verifySsl` | Verify TLS certificates when connecting to Nextcloud (`NEXTCLOUD_VERIFY_SSL`) | `true` |
| `nextcloud.caBundle` | In-container path to a PEM CA bundle for a private CA (`NEXTCLOUD_CA_BUNDLE`); mount the file via `volumes`/`volumeMounts` | `""` |

**Smart Defaults:**
- `*mcpServerUrl`: If not set, automatically uses ingress host (if enabled) or `http://localhost:8000` (for port-forward setups)
- `**publicIssuerUrl`: If not set, defaults to `nextcloud.host`. **Only used for authorization endpoints** that browsers must access. All server-to-server endpoints (token, JWKS, introspection, userinfo) use URLs from OIDC discovery without rewriting

#### Authentication

| Parameter | Description | Default |
|-----------|-------------|---------|
| `auth.mode` | Authentication mode: `basic` or `oauth` | `basic` |
| `auth.basic.username` | Nextcloud username (basic auth) | `""` |
| `auth.basic.password` | Nextcloud password (basic auth) | `""` |
| `auth.basic.existingSecret` | Use existing secret for credentials | `""` |
| `auth.oauth.clientId` | OAuth client ID (OAuth mode, optional) | `""` |
| `auth.oauth.clientSecret` | OAuth client secret (OAuth mode, optional) | `""` |
| `auth.oidc.discoveryUrl` | OIDC discovery URL advertised on `/api/v1/status` (mode-agnostic); set to your Nextcloud OIDC discovery URL so MCP clients on managed NC skip their localhost discovery fallback | `""` |

#### Data Storage

The `/app/data` directory is used for application data (token databases, Qdrant persistent storage, etc.). It is always mounted as writable to support the read-only root filesystem security context.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `dataStorage.enabled` | Enable persistent storage for `/app/data` | `false` |
| `dataStorage.size` | Size of data storage PVC | `1Gi` |
| `dataStorage.storageClass` | Storage class (leave empty for default) | `""` |
| `dataStorage.accessMode` | Access mode | `ReadWriteOnce` |
| `dataStorage.existingClaim` | Use existing PVC | `""` |

**When to enable persistence:**
- Multi-user basic auth with offline access (stores `tokens.db`)
- OAuth/Login Flow v2 (DCR client registrations and app passwords also live in `tokens.db`)
- Qdrant persistent mode (stores vector database)
- Any feature requiring persistent app data

**When persistence is disabled:** Uses `emptyDir` (non-persistent, data lost on pod restart, but directory remains writable).

#### MCP Server Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `mcp.transport` | Transport mode | `streamable-http` |
| `mcp.port` | Server port (used by both auth modes) | `8000` |
| `mcp.extraArgs` | Additional command-line arguments | `[]` |
| `mcp.forwardedAllowIps` | Hosts/CIDRs whose `X-Forwarded-For` is trusted, e.g. the pod CIDR. Empty trusts only `127.0.0.1`, so a proxied deployment logs the proxy's address and buckets every client into one DCR rate limit. Requires appVersion >= 0.170.1 | `""` |

The `extraArgs` parameter allows you to pass additional command-line arguments to the MCP server. This is useful for enabling debug logging, enabling specific apps, or other runtime configuration.

**Example:**
```yaml
mcp:
  extraArgs:
    - "--log-level"
    - "debug"
    - "--enable-app"
    - "notes"
```

#### Image Configuration

| Parameter | Description | Default |
|-----------|-------------|---------|
| `image.repository` | Container image repository | `ghcr.io/cbcoutinho/nextcloud-mcp-server` |
| `image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `image.tag` | Image tag for the API and all ingest worker Deployments. Empty uses the chart's `appVersion` | `""` |

#### Resources

| Parameter | Description | Default |
|-----------|-------------|---------|
| `resources.limits.cpu` | CPU limit | `1000m` |
| `resources.limits.memory` | Memory limit | `512Mi` |
| `resources.requests.cpu` | CPU request | `100m` |
| `resources.requests.memory` | Memory request | `128Mi` |

#### Service

| Parameter | Description | Default |
|-----------|-------------|---------|
| `service.type` | Service type | `ClusterIP` |
| `service.port` | Service port | `8000` |

#### Ingress

| Parameter | Description | Default |
|-----------|-------------|---------|
| `ingress.enabled` | Enable ingress | `false` |
| `ingress.className` | Ingress class name | `""` |
| `ingress.hosts` | Ingress host configuration | See values.yaml |
| `ingress.tls` | Ingress TLS configuration | `[]` |

#### Autoscaling

| Parameter | Description | Default |
|-----------|-------------|---------|
| `autoscaling.enabled` | Enable HPA | `false` |
| `autoscaling.minReplicas` | Minimum replicas | `1` |
| `autoscaling.maxReplicas` | Maximum replicas | `10` |
| `autoscaling.targetCPUUtilizationPercentage` | Target CPU % | `80` |
| `apiSelectorComponent` | Add `app.kubernetes.io/component: api` to the API Deployment selector so it does not match ingest-worker pods (needed when the API and the workers each have an HPA). Changing it on an existing release requires recreating the API Deployment, see [Enabling `apiSelectorComponent`](#enabling-apiselectorcomponent) | `false` |

#### Health Probes

| Parameter | Description | Default |
|-----------|-------------|---------|
| `livenessProbe.httpGet.path` | Liveness probe endpoint | `/health/live` |
| `livenessProbe.initialDelaySeconds` | Initial delay for liveness | `30` |
| `livenessProbe.periodSeconds` | Check interval for liveness | `10` |
| `readinessProbe.httpGet.path` | Readiness probe endpoint | `/health/ready` |
| `readinessProbe.initialDelaySeconds` | Initial delay for readiness | `10` |
| `readinessProbe.periodSeconds` | Check interval for readiness | `5` |

The application exposes HTTP health check endpoints:
- `/health/live` - Liveness probe (checks if application is running)
- `/health/ready` - Readiness probe (checks if application is ready to serve traffic)

#### Document Processing (Optional)

There is no master switch — app `>= 0.151.0` removed `ENABLE_DOCUMENT_PROCESSING`, and each optional processor registers from its own `ENABLE_*` flag. Enable the processors you want directly; `documentProcessing.enabled` no longer exists.

With app `>= 0.195.0`, `.docx`/`.xlsx`/`.pptx` and Outlook `.msg` are read in-process and need none of these. Legacy `.doc`/`.xls`/`.ppt` and ODF `.odt`/`.ods`/`.odp` are converted by a shared Collabora Online (coolwsd) instance, such as the one serving Nextcloud Office: set `documentProcessing.collabora.url`. coolwsd answers `convert-to` only for clients in its `net.post_allow` list, whose default covers private ranges.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `documentProcessing.defaultProcessor` | Default processor | `unstructured` |
| `documentProcessing.unstructured.enabled` | Enable Unstructured.io processor | `false` |
| `documentProcessing.unstructured.apiUrl` | Unstructured API URL | `http://unstructured:8000` |
| `documentProcessing.tesseract.enabled` | Enable Tesseract OCR | `false` |
| `documentProcessing.collabora.url` | Collabora Online (coolwsd) base URL for legacy/ODF office files (`COLLABORA_URL`, app `>= 0.195.0`); empty = those types are not claimed | `""` |
| `documentProcessing.collabora.timeoutSeconds` | Per-file `convert-to` request timeout (`COLLABORA_TIMEOUT_SECONDS`) | `60` |

#### Webhooks (Optional)

Change events reach the MCP server from the [Astrolabe](https://github.com/cbcoutinho/astrolabe) Nextcloud app. It subscribes to Nextcloud's events and POSTs each one to the server's `/webhooks/nextcloud` receiver with `Authorization: Bearer <secret>`, so vector sync reacts in near real-time instead of waiting for the next polling scan. The MCP server registers nothing with Nextcloud; set Astrolabe's `mcp_webhook_secret` system config to the same secret. A secret is **required** to enable the receiver ([GHSA-8vh3-g2qg-2h2c](https://github.com/cbcoutinho/nextcloud-mcp-server/security/advisories/GHSA-8vh3-g2qg-2h2c)). When **unset** the route is not mounted and vector sync relies on the periodic polling scanner.

The secret is injected only into the API pod; the ingest worker (`ingest.splitWorker: true`) drains the queue and never handles webhooks.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `webhooks.secret` | Inline webhook secret (`WEBHOOK_SECRET`). **Must be ≥16 characters.** Ignored if `existingSecret` is set | `""` |
| `webhooks.existingSecret` | Use an existing Secret holding the webhook secret instead of creating one | `""` |
| `webhooks.secretKey` | Key in the Secret that holds the webhook secret | `webhook-secret` |

Generate a secret with e.g. `python -c "import secrets; print(secrets.token_urlsafe(32))"`.

#### Vector Search & Semantic Capabilities (Optional)

Enable semantic search capabilities with BM25 hybrid search by deploying a vector database (Qdrant) and embedding service (Ollama or OpenAI).

**Semantic Search Configuration:**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `semanticSearch.enabled` | Enable semantic search and background vector synchronization | `false` |
| `semanticSearch.scanInterval` | Scan interval in seconds | `3600` |
| `semanticSearch.processorWorkers` | Number of concurrent processor workers | `3` |
| `semanticSearch.queueMaxSize` | Maximum queue size for pending documents | `10000` |
| `semanticSearch.embeddingExtraConcurrentRequests` | Extra embedding requests at once per process while indexing, on any vector store (`EMBEDDING_EXTRA_CONCURRENT_REQUESTS`). Empty keeps the server's default (4; 0 with Ollama). Server v0.310.0+ | `""` |
| `semanticSearch.excludedTags` | Comma-separated Nextcloud tag names to exclude from indexing (`EXCLUDED_TAGS`) | `""` |
| `semanticSearch.vectorTag` | Nextcloud tag marking files for hybrid (dense + BM25 sparse) indexing (`VECTOR_SYNC_TAG`) | `"vector-index"` |
| `semanticSearch.keywordTag` | Nextcloud tag marking files for keyword-only (BM25 sparse) indexing (`VECTOR_SYNC_KEYWORD_TAG`); set `""` to disable; hybrid wins when a file carries both | `"keyword-index"` |
| `semanticSearch.indexableMimeTypes` | Comma-separated MIME types that tagged-file discovery indexes (`VECTOR_SYNC_INDEXABLE_MIME_TYPES`, app `>= 0.195.0`). Empty keeps the app default: PDF, `.docx`/`.xlsx`/`.pptx`, `.msg`. Legacy/ODF types need `documentProcessing.collabora.url` | `""` |
| `semanticSearch.rerank.enabled` | Make cross-encoder reranking available (`SEARCH_RERANK_ENABLED`). Requires a gateway — see note below | `false` |
| `semanticSearch.rerank.model` | Provider-namespaced reranker model id (`SEARCH_RERANK_MODEL`) | `"local/BAAI/bge-reranker-v2-m3"` |
| `semanticSearch.rerank.poolSize` | Retrieval candidates to rerank (`SEARCH_RERANK_POOL_SIZE`) | `200` |
| `semanticSearch.rerank.timeoutSeconds` | Rerank request budget; on expiry the search degrades to retrieval order (`SEARCH_RERANK_TIMEOUT_SECONDS`) | `30.0` |
| `semanticSearch.rerank.maxConcurrency` | Concurrent rerank calls per pod (`SEARCH_RERANK_MAX_CONCURRENCY`) | `1` |
| `semanticSearch.imageEmbeddings.model` | Image embedding model id on the text-embedding provider (`IMAGE_EMBEDDING_MODEL`); empty = off. Server v0.217.0+ — see note below | `""` |
| `semanticSearch.imageEmbeddings.dimensions` | Optional output width the model supports (`IMAGE_EMBEDDING_DIMENSIONS`) | `null` |
| `semanticSearch.imageEmbeddings.scoreThreshold` | Image-search score floor in `[-1, 1]`; required for the feature to turn on (`IMAGE_SEARCH_SCORE_THRESHOLD`) | `null` |
| `semanticSearch.imageEmbeddings.maxSourceBytes` | Max source image size in bytes; server default 50 MB (`IMAGE_EMBEDDING_MAX_SOURCE_BYTES`) | `null` |
| `semanticSearch.sar.enabled` | Serve subject access request cases and redacted export (`SAR_ENABLED`, server 0.198.0+). Requires a gateway — see note below | `false` |
| `semanticSearch.sar.ner.model` | Name-detection model for redaction, gateway-namespaced (`NER_MODEL`) | `"local/urchade/gliner_multi_pii-v1"` |
| `semanticSearch.sar.ner.timeoutSeconds` | Per-request name-detection budget (`NER_TIMEOUT_SECONDS`) | `120` |
| `semanticSearch.sar.ner.batchSize` | Texts per name-detection request; raise on a GPU backend (`NER_BATCH_SIZE`) | `8` |
| `semanticSearch.sar.ner.threshold` | Minimum confidence, in (0, 1], for a span to count as a person (`NER_THRESHOLD`) | `0.5` |

**Reranking** is off by default and opt-in **per request** — enabling it in
values only makes the capability available; callers still pass `rerank: true`
(the `nc_semantic_search` tool argument, or the `rerank` field on
`POST /api/v1/search`), and `GET /api/v1/status` advertises `rerank_available`
so a client can discover it before asking. Existing callers are unaffected.

It **requires a model gateway**. As with the OCR `gateway` provider, the gateway
URL and M2M credentials (`EMBEDDING_GATEWAY_URL` / `_TOKEN_URL` / `_CLIENT_ID` /
`_CLIENT_SECRET` / `_SCOPE`) are intentionally **not** part of this public chart —
supply them from your private overlay via `extraEnv`. Setting
`semanticSearch.rerank.enabled: true` without `EMBEDDING_GATEWAY_URL` makes the
server raise at startup rather than silently serve unreranked results.

**Image embeddings** (ADR-042) index and search images and need server
v0.217.0 or later. Turning them on takes both a `model` and a
`scoreThreshold` (no default floor ships). They are off by default — an
empty `model` means off — because every indexed image is a paid embedding call
that sends the image bytes to the provider. They use the same provider as text
embeddings (`EMBEDDING_PROVIDER`). Each key is rendered only when set.

**Subject access requests (SAR)** are off by default and enabled **per
deployment** with `semanticSearch.sar.enabled: true`, for the tenants that
handle subject access requests. That turns on the `sar_case_*` MCP tools, the
`/api/v1/sar/*` routes, the `sar.read`/`sar.write` scopes, and
`sar_available` on `GET /api/v1/status`, which is what makes Astrolabe show its
SAR page. Like reranking it **requires the model gateway** (third-party names
are detected through its `/v1/ner`), supplied via `extraEnv`; the server
refuses to start with SAR enabled and no gateway. Needs server 0.198.0 or
later: earlier releases served SAR whenever a gateway was configured.

**Ingest Queue Configuration (Deck #183):**

procrastinate is **opt-in**. By default document processing runs in-process via anyio task groups (`INGEST_QUEUE=memory`) — even with a PostgreSQL database backend. Set `ingest.splitWorker=true` to split ingest into a procrastinate Postgres queue (`INGEST_QUEUE=postgres`, `MCP_ROLE=api`) drained by a dedicated worker Deployment (`MCP_ROLE=worker`). Requires a PostgreSQL `database.url`/`database.existingSecret`.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `ingest.splitWorker` | Split ingest into a procrastinate queue + worker Deployment (opt-in; requires PostgreSQL). When `false`, processing stays in-process | `false` |
| `ingest.worker.replicaCount` | Worker replicas (a floor; a KEDA ScaledObject may manage scale-to-zero) | `1` |
| `ingest.worker.concurrency` | Max concurrent jobs per worker, passed as CLI `--concurrency` (beats `VECTOR_SYNC_*_CONCURRENCY`). Empty → `VECTOR_SYNC_PROCESSOR_WORKERS`, or `16` under the Lance defaults below. Per tier: `tiers[].concurrency` | `""` |
| `ingest.worker.prepareSlots` | Documents prepared (fetched, chunked, embedded) at once per worker process, rendered as env `INGEST_PREPARE_SLOTS`. Empty → not rendered (no limit), or `min(4, concurrency)` under the Lance defaults. Must not exceed the worker's jobs. Needs server `0.308.0`+. Per tier: `tiers[].prepareSlots` | `""` |
| `ingest.worker.resources` | Worker resource requests/limits | requests `100m`/`512Mi`, limits `1`/`1Gi` |
| `ingest.worker.nodeSelector` | Worker node selector | `{}` |
| `ingest.worker.tolerations` | Worker tolerations | `[]` |
| `ingest.worker.affinity` | Worker affinity | `{}` |
| `ingest.worker.extraEnv` | Extra env for the worker Pods only (appended after the shared `extraEnv`) | `[]` |

**Worker job concurrency and prepare slots (Deck #2892):**

- **Lance defaults.** With `vectorStore.backend: lance` and a server of `0.308.0` or later, the untiered worker and the `fast` tier get `--concurrency 16` and `INGEST_PREPARE_SLOTS=4` unless you set them. The `structured` and `ocr` tiers keep the server default: their preparation (parsing behind `documentPipeline.parseProcessSlots`, or a long OCR call) is the bottleneck, so many jobs waiting for few slots would exceed `INGEST_PREPARE_WAIT_SECONDS` and be deferred repeatedly, each deferral using up the job's transient-retry budget. Qdrant gets no defaults; an explicit `prepareSlots` is still rendered there.
- **Your values win**, per tier first, then `ingest.worker.*`, then the Lance default. With only `concurrency` set, the Lance slot default is `min(4, concurrency)`. An `INGEST_PREPARE_SLOTS` entry in `extraEnv`/`ingest.worker.extraEnv` replaces the chart's own. Set concurrency through these values: the chart does not read `settings.content` or `VECTOR_SYNC_*_CONCURRENCY`, and the CLI `--concurrency` it passes beats those variables.
- **Version.** The minimum version is read from the image tag's release core: a leading `v` and any `-…`/`+…` suffix are ignored (`v0.308.0-p1.2.3` counts as `0.308.0`); a tag without one (a digest or branch tag) counts as new. Older servers silently ignore `INGEST_PREPARE_SLOTS`, so the defaults are not applied there and an explicit `prepareSlots` fails rendering.
- **Choosing jobs J and slots P.** Per worker process, `M ≈ M_base + P·m_prep + S·m_parse + Q·r + J·m_doc`: `P·m_prep` for documents being prepared, `S·m_parse` for the parse subprocesses (`parseProcessSlots` × up to `parseMemLimitMb`), `Q·r` for the Lance writer queue (at most 5000 rows of about 31 KB at 768 dimensions to 39 KB at 1024, ≈ 150-195 MB), and `J·m_doc` for built points waiting for their commit (≈ 0.8 MB for a 20-chunk PDF, ≈ 39 MB for a 1000-chunk document). 16/4 is sized for the default 1Gi limit; for workers with a memory limit of at least 2.5Gi, `concurrency: "32"` with `prepareSlots: "8"` is the tested setting.
- **Startup rule.** The server refuses to start unless `INGEST_PREPARE_WAIT_SECONDS` (600, counted only when slots are set) + 2 × `LANCE_WRITE_MAX_WAIT` (10s, Lance only) ≤ `INGEST_DOING_MAX_SECONDS` (1800) / 2. The chart sets none of these; keep the rule when you change them via `settings.content`, `extraEnv` or `vectorStore.lance.write.maxWait`.
- **Autoscaling.** Worker autoscaling is not part of this chart (its HPA targets the API only); apply a KEDA ScaledObject at the platform layer. If it scales on pending jobs per replica, use a target of at least the worker's job concurrency, so a replica is busy before the next one starts.

**Per-role env scoping:** the two roles no longer receive identical env. The
OAuth/OIDC *server* leg — `NEXTCLOUD_MCP_SERVER_URL`,
`NEXTCLOUD_PUBLIC_ISSUER_URL`, `NEXTCLOUD_OIDC_SCOPES`,
`NEXTCLOUD_OIDC_CLIENT_ID`/`_SECRET`, `OIDC_DISCOVERY_URL` — plus
`WEBHOOK_SECRET` go to the API pod only. The worker never
runs the HTTP/OAuth stack; it authenticates to Nextcloud with the app password it
decrypts from the database, so it keeps `MCP_DEPLOYMENT_MODE`, `TOKEN_STORAGE_DB`,
`TOKEN_ENCRYPTION_KEY`, `DATABASE_URL`, the single-user BasicAuth credentials, and
all storage/embedding/document config. For your own vars: `extraEnv` lands on both
roles, `extraEnvApi` on the API pod only, `ingest.worker.extraEnv` on the worker
pods only.

**Document Chunking Configuration:**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `documentChunking.chunkSize` | Number of words per chunk for embedding | `512` |
| `documentChunking.chunkOverlap` | Number of overlapping words between chunks | `50` |

**Chunking Strategy:**
- **Small chunks (256-384)**: Better precision for searches, more storage overhead
- **Medium chunks (512-768)**: Balanced approach (recommended for most use cases)
- **Large chunks (1024+)**: Better context preservation, less precise matching
- **Overlap**: Should be 10-20% of chunk size to preserve context across boundaries

**Vector store:**

`vectorStore.backend` selects where the search index lives: `qdrant` (default, configured under `qdrant`) or `lance`, which keeps it as [Lance](https://github.com/lance-format/lance) tables in S3-compatible object storage or in a local folder. Lance needs a server v0.290.0 or later, and `commit: postgres` needs v0.298.0 or later.

> **Changing the backend does not move an existing index.** The server starts with an empty one and indexes every document again.

```yaml
vectorStore:
  backend: lance
  lance:
    tableUri: s3://my-bucket/index
    commit: postgres # storage without conditional writes; uses `database`
    s3:
      endpoint: https://s3.example.com
      existingSecret: lance-s3 # keys access-key-id and secret-access-key
    search:
      indexCacheSizeBytes: 1073741824 # raise the memory limits with it
```

| Parameter | Description | Default |
|-----------|-------------|---------|
| `vectorStore.backend` | `qdrant` or `lance` (`VECTOR_BACKEND`) | `qdrant` |
| `vectorStore.lance.tableUri` | `s3://bucket/prefix` or a local folder; required with `lance`. A folder under `/app/data` uses the data volume and works for a single pod only | `""` |
| `vectorStore.lance.commit` | `auto`, `conditional` or `postgres`; empty keeps the server's default | `""` |
| `vectorStore.lance.versionStore.existingSecret` / `.secretKey` | Secret with the PostgreSQL URL of the `postgres` commit method; empty uses the server's own `database` | `""` / `dsn` |
| `vectorStore.lance.s3.endpoint` / `.region` | S3 endpoint (empty: AWS S3) and region | `""` |
| `vectorStore.lance.s3.pathStyle` | Path-style addressing, as MinIO usually needs | `false` |
| `vectorStore.lance.s3.unsignedPayload` | Send unsigned request bodies | `false` |
| `vectorStore.lance.s3.existingSecret` | Secret with fixed keys, under `accessKeyIdKey` and `secretAccessKeyKey` | `""` |
| `vectorStore.lance.s3.webIdentity.roleArn` / `.tokenFile` / `.stsEndpoint` | Login with a mounted token file instead of fixed keys. Sets the standard `AWS_*` variables and turns the instance metadata lookup off | `""` |
| `vectorStore.lance.search.indexCacheSizeBytes` | Index cache per process (`LANCE_INDEX_CACHE_SIZE_BYTES`). Raise it together with the memory limits | `""` |
| `vectorStore.lance.search.metadataCacheSizeBytes` | Metadata cache per process (`LANCE_METADATA_CACHE_SIZE_BYTES`) | `""` |
| `vectorStore.lance.search.nprobes` | Index partitions a search reads (`LANCE_NPROBES`) | `""` |
| `vectorStore.lance.search.candidates` | Candidates re-ranked with full vectors (`LANCE_SEARCH_CANDIDATES`); `0` turns the re-rank off | `""` |
| `vectorStore.lance.search.exactScanMaxRows` | Largest table or filter result that is searched exactly (`LANCE_EXACT_SCAN_MAX_ROWS`) | `""` |
| `vectorStore.lance.search.preloadTimeoutSeconds` | Longest time the API pod stays unready to load the indexes (`LANCE_PRELOAD_TIMEOUT_SECONDS`) | `""` |
| `vectorStore.lance.search.indexWatchSeconds` | How often the API pod looks for new or updated indexes (`LANCE_INDEX_WATCH_SECONDS`); `0` turns it off. Server v0.313.0+ | `""` |
| `vectorStore.lance.write.maxWait` / `.minRows` | Longest wait for a shared commit (`LANCE_WRITE_MAX_WAIT`) and the queued rows that end it (`LANCE_WRITE_MIN_ROWS`). Server v0.308.0+ | `""` |
| `vectorStore.lance.write.batchMaxRows` / `.queueMaxRows` | Most rows per commit (`LANCE_WRITE_BATCH_MAX_ROWS`) and in the queue (`LANCE_WRITE_QUEUE_MAX_ROWS`, server v0.308.0+) | `""` |
| `vectorStore.lance.upkeep.minInterval` | Shortest time between two upkeeps during imports (`LANCE_UPKEEP_MIN_INTERVAL`); `0` turns upkeep and key-index refresh off. Server v0.307.0+ | `""` |
| `vectorStore.lance.upkeep.smallFragments` / `.unindexedRows` | Small files (`LANCE_UPKEEP_SMALL_FRAGMENTS`) or unindexed rows (`LANCE_UPKEEP_UNINDEXED_ROWS`) that start an upkeep. Server v0.307.0+ | `""` |
| `vectorStore.lance.upkeep.keyIndexUnindexedRows` | Unindexed rows that start a refresh of the indexes writes use (`LANCE_KEY_INDEX_UNINDEXED_ROWS`); `0` turns it off. Server v0.313.0+ | `""` |
| `vectorStore.lance.upkeep.vectorBuildMaxRows` | Largest table the upkeep builds a missing vector index on (`LANCE_UPKEEP_VECTOR_BUILD_MAX_ROWS`). Server v0.312.0+ | `""` |
| `vectorStore.lance.vectorIndex.type` / `.partitions` / `.numBits` / `.sampleRate` | How the vector index is built (`LANCE_VECTOR_INDEX_*`) | `""` |
| `vectorStore.lance.vectorIndex.buildMaxRows` | Largest table the maintenance command builds indexes on (`LANCE_INDEX_BUILD_MAX_ROWS`). Server v0.301.0+ | `""` |
| `vectorStore.lance.settings` | Any other `LANCE_*` setting, by its environment variable name. Also accepts the settings above, but not in both places | `{}` |
| `vectorStore.lance.maintenanceJob.enabled` | Maintain the table in a daily CronJob instead of inside the server, for ingest workers that scale to zero. Turns the schedule in the server off. Needs a server v0.299.0 or later and an `s3://` table or a folder that several pods can mount, and `database.url` or `database.existingSecret` | `false` |
| `vectorStore.lance.maintenanceJob.schedule` | Cron schedule. Spread the times when many releases share a cluster | `30 3 * * *` |
| `vectorStore.lance.maintenanceJob.activeDeadlineSeconds` / `.resources` | Time limit and resources of a run. The memory limit must leave room for the index cache | `3600` / see `values.yaml` |

An empty tuning value renders nothing, so the server's default applies; `0` is passed on. The defaults are in the server's `docs/configuration.md`. A server older than the version named above ignores the setting.

**Qdrant Vector Database:**

Qdrant supports four deployment modes via `qdrant.mode`:

| Mode | Description | When to Use |
|------|-------------|-------------|
| `memory` | In-memory (`:memory:`), zero config | Development, small ephemeral workloads |
| `persistent` | Local file storage in `/app/data/qdrant` | Single-pod with persistent volume |
| `sidecar` | Qdrant runs as a sidecar container reachable on `localhost` | Single-pod with no external dependency, full Qdrant features |
| `network` | External Qdrant service or `qdrant/qdrant` subchart | Production, shared/scaled Qdrant |

**Sidecar mode** (`qdrant.mode: sidecar`) deploys the upstream `qdrant/qdrant` image alongside the MCP server container in the same pod. The MCP server connects via `localhost:6333`, and persistence piggybacks on `dataStorage` (set `dataStorage.enabled: true` for durability). The qdrant `/metrics` endpoint is exposed through the Service and ServiceMonitor automatically.

The `sidecar.image.tag` is tracked by Renovate; the `network` subchart's image is governed by the upstream qdrant Helm chart and is not overridden here.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `qdrant.mode` | Deployment mode (`memory`, `persistent`, `sidecar`, `network`) | `memory` |
| `qdrant.collection` | Collection name for vector data | `nextcloud_content` |
| `qdrant.sidecar.image.repository` | Sidecar image repository | `docker.io/qdrant/qdrant` |
| `qdrant.sidecar.image.tag` | Sidecar image tag (Renovate-managed) | `v1.17.1` |
| `qdrant.sidecar.apiKey` | Optional API key for sidecar (rarely needed) | `""` |
| `qdrant.sidecar.resources` | Resources for the sidecar container | See `values.yaml` |
| `qdrant.networkMode.deploySubchart` | Deploy `qdrant/qdrant` as a subchart | `false` |
| `qdrant.networkMode.externalUrl` | External Qdrant URL (when `deploySubchart: false`) | `""` |
| `qdrant.subchart.persistence.size` | Storage size when subchart is deployed | `10Gi` |
| `qdrant.subchart.resources` | Resources for the qdrant subchart | See `values.yaml` |

**Ollama Embedding Service:**

Ollama is deployed as a subchart when `ollama.enabled` is `true`. All configuration values are passed through to the [ollama/ollama](https://github.com/otwld/ollama-helm) chart. Alternatively, set `ollama.url` to use an external Ollama instance.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `ollama.enabled` | Deploy Ollama as a subchart | `false` |
| `ollama.url` | External Ollama URL (use with `enabled: false`) | `""` |
| `ollama.embeddingModel` | Embedding model to use | `nomic-embed-text` |
| `ollama.verifySsl` | Verify SSL certificates | `true` |
| `ollama.replicaCount` | Number of Ollama replicas | `1` |
| `ollama.ollama.models.pull` | Models to pull on startup | `["nomic-embed-text"]` |
| `ollama.persistentVolume.enabled` | Enable persistent storage | `true` |
| `ollama.persistentVolume.size` | Storage size for models | `20Gi` |
| `ollama.resources.requests.cpu` | CPU request | `500m` |
| `ollama.resources.requests.memory` | Memory request | `1Gi` |
| `ollama.resources.limits.cpu` | CPU limit | `2000m` |
| `ollama.resources.limits.memory` | Memory limit | `4Gi` |

**OpenAI Embedding Provider (Alternative):**

Use OpenAI or any OpenAI-compatible API instead of Ollama.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `openai.enabled` | Enable OpenAI embedding provider | `false` |
| `openai.apiKey` | OpenAI API key | `""` |
| `openai.existingSecret` | Use existing secret for API key | `""` |
| `openai.secretKey` | Key in secret containing API key | `api-key` |
| `openai.baseUrl` | Custom API endpoint (optional) | `""` |

**Mistral Embedding Provider (Alternative):**

A first-class Mistral provider, distinct from the OpenAI-compatible path. `MISTRAL_API_KEY` alone enables it. Enabling this block also supplies the credentials used by the **Mistral-direct OCR backend** (see PDF Pipeline & OCR below).

| Parameter | Description | Default |
|-----------|-------------|---------|
| `mistral.enabled` | Enable Mistral embedding provider (and provide `MISTRAL_API_KEY` for Mistral-direct OCR) | `false` |
| `mistral.apiKey` | Mistral API key (ignored if `existingSecret` set) | `""` |
| `mistral.existingSecret` | Use existing secret for API key | `""` |
| `mistral.secretKey` | Key in secret containing API key | `api-key` |
| `mistral.embeddingModel` | Embedding model (1024-dim default) | `mistral-embed` |
| `mistral.baseUrl` | Custom API endpoint, e.g. `https://api.mistral.ai/v1` (`MISTRAL_BASE_URL`) | `""` |

#### PDF Pipeline & OCR (Optional)

A tiered PDF extraction pipeline runs on the **semantic-search / vector-ingestion path** (whenever `semanticSearch.enabled` is `true` and a PDF is indexed). It is **separate from** the optional `documentProcessing` processors above — enabling OCR here does **not** require any of them.

PDFs are extracted with a fast tier (`pypdfium2`); scanned / no-text-layer PDFs can optionally be escalated to **tier-3 OCR**. OCR has two interchangeable backends, selected by `documentPipeline.ocr.provider`:

- **`mistral`** — calls the Mistral OCR API directly from the pod. Enable the `mistral` block so `MISTRAL_API_KEY` is present. Works for any self-hoster.
- **`gateway`** — routes OCR through a model gateway (no provider keys in the pod). The gateway URL + M2M credentials (`EMBEDDING_GATEWAY_URL` / `_TOKEN_URL` / `_CLIENT_ID` / `_CLIENT_SECRET` / `_SCOPE`) are **intentionally not part of this chart**; supply them from your own overlay via `extraEnv` (see below).
- **`auto`** — prefer the gateway if `EMBEDDING_GATEWAY_URL` is set, else Mistral if `MISTRAL_API_KEY` is set, else OCR stays disabled.

OCR backend selection is independent of the embedding provider — you can embed via Ollama/OpenAI and OCR via Mistral/gateway.

| Parameter | Description | Default |
|-----------|-------------|---------|
| `documentPipeline.tier1Engine` | Fast-tier PDF engine: `pypdfium2` (default) or `pymupdf` (deprecated rollback) | `pypdfium2` |
| `documentPipeline.classifyEnabled` | Record tier-0 classification metrics | `true` |
| `documentPipeline.glyphCorruptionRatio` | Doc-level C0-control-char ratio above which a glyph-corrupt (broken `/ToUnicode`) text layer escalates `fast`→`structured` (pymupdf); `0` disables | `0.02` |
| `documentPipeline.parseTimeoutSeconds` | Per-PDF parse timeout (seconds) | `120` |
| `documentPipeline.parseMemLimitMb` | RLIMIT_AS memory cap for the parse subprocess (MB) | `1536` |
| `documentPipeline.parsePageWindow` | Pages per window for both page-walking passes — pypdfium2 text extraction and (since app 0.141.3) pymupdf chunk-bbox computation; bounds peak RSS on page-heavy PDFs; `0` disables windowing | `100` |
| `documentPipeline.parseProcessSlots` | Max concurrent isolated parse subprocesses (otherwise `os.cpu_count()`) | `2` |
| `documentPipeline.pdfGraphicsLimit` | Max vector graphics per PDF before bailing (pymupdf path) | `1000` |
| `documentPipeline.markdownMaxPages` | Page ceiling for structured-tier markdown reconstruction; above it the raw text layer is returned instead (`to_markdown` is superlinear in page count and otherwise burns the whole timeout); `0` disables markdown. Requires app >= 0.141.2 | `150` |
| `documentPipeline.maxPdfSizeMb` | Pre-parse size cap (MB); larger PDFs fail fast (`oversize`) instead of burning the timeout; `0` disables | `50` |
| `documentPipeline.streamDownloadEnabled` | Stream document downloads to a spool file instead of buffering the whole body in memory | `true` |
| `documentPipeline.spoolDir` | Directory the ingest spool writes to. Anything other than `/tmp` (or a path under it) is bring-your-own-volume: you must add a `volumes`/`volumeMounts` pair covering it, or the chart fails to render | `/tmp` |
| `documentPipeline.spoolSizeLimit` | `sizeLimit` on the `/tmp` emptyDir backing the spool. This emptyDir lives on the node's root filesystem, so an unbounded spool competes with the kubelet; empty string leaves it unbounded | `2Gi` |
| `documentPipeline.ocr.enabled` | Enable tier-3 OCR for scanned PDFs | `false` |
| `documentPipeline.ocr.provider` | OCR backend: `auto`, `gateway`, `mistral`, `none` | `auto` |
| `documentPipeline.ocr.model` | Provider-namespaced OCR model id | `mistral/mistral-ocr-latest` |
| `documentPipeline.ocr.timeoutSeconds` | OCR backend request timeout (seconds) | `180` |
| `documentPipeline.ocr.mode` | OCR execution mode: `sync` (inline) or `batch` (async gateway Batch OCR; **requires a gateway**) | `sync` |
| `documentPipeline.ocr.batchPollSeconds` | Batch mode only: seconds between batch-job polls | `120` |
| `documentPipeline.ocr.batchMaxWaitSeconds` | Batch mode only: hard deadline (seconds from submit) before a pending batch job is abandoned | `86400` |
| `documentPipeline.ocr.minTextQuality` | Escalation: text-quality score `[0,1]` below which a page is junk and OCR-worthy | `0.5` |
| `documentPipeline.ocr.pageFraction` | Escalation: fraction of sampled pages `[0,1]` that must be OCR-worthy before the whole doc escalates | `0.5` |
| `documentPipeline.ocr.minPageChars` | Escalation: a page with fewer extracted chars than this counts as near-empty | `16` |
| `documentPipeline.ocr.detectScanned` | Escalation: run raster-image analysis to detect scanned pages (OCR-enabled only) | `true` |
| `documentPipeline.ocr.images` | Also OCR standalone PNG/JPEG/WebP files (`DOCUMENT_OCR_IMAGES`; OCR-enabled only; server v0.218.0+) | `false` |

**Enable OCR via Mistral directly:**

```yaml
semanticSearch:
  enabled: true
documentPipeline:
  ocr:
    enabled: true
    provider: mistral
mistral:
  enabled: true
  existingSecret: mistral-api-key   # or set mistral.apiKey
```

**Enable OCR via a model gateway** (gateway connection details supplied by your own overlay, keeping them out of the public chart values):

```yaml
semanticSearch:
  enabled: true
documentPipeline:
  ocr:
    enabled: true
    provider: gateway
# Gateway URL + M2M creds injected via extraEnv (not chart-native):
extraEnv:
  - name: EMBEDDING_GATEWAY_URL
    value: "https://<gateway-host>"
  - name: EMBEDDING_GATEWAY_TOKEN_URL
    value: "https://<idp>/.../token"
  - name: EMBEDDING_GATEWAY_SCOPE
    value: "<gateway>/embed"
  - name: EMBEDDING_GATEWAY_CLIENT_ID
    valueFrom:
      secretKeyRef: { name: gateway-creds, key: client_id }
  - name: EMBEDDING_GATEWAY_CLIENT_SECRET
    valueFrom:
      secretKeyRef: { name: gateway-creds, key: client_secret }
```

#### Observability & Monitoring

The chart includes comprehensive observability features including Prometheus metrics, OpenTelemetry tracing, and Grafana dashboards.

**Metrics Configuration:**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `observability.metrics.enabled` | Enable Prometheus metrics | `true` |
| `observability.metrics.port` | Metrics port | `9090` |
| `observability.metrics.path` | Metrics endpoint path | `/metrics` |

**Tracing Configuration:**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `observability.tracing.enabled` | Enable OpenTelemetry tracing | `false` |
| `observability.tracing.endpoint` | OTLP collector endpoint | `""` |
| `observability.tracing.serviceName` | Service name in traces | `nextcloud-mcp-server` |
| `observability.tracing.samplingRate` | Trace sampling rate (0.0-1.0); passed as the sampler arg (`OTEL_TRACES_SAMPLER_ARG`) | `1.0` |
| `observability.tracing.sampler` | OTEL sampler strategy (`OTEL_TRACES_SAMPLER`): `always_on`, `always_off`, `traceidratio`, `parentbased_*` | `always_on` |
| `observability.tracing.verifySsl` | Verify TLS to the OTLP endpoint (`OTEL_EXPORTER_VERIFY_SSL`) | `false` |

**Profiling Configuration (Pyroscope, requires appVersion ≥ 0.137.0):**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `observability.profiling.enabled` | Enable continuous profiling; pushes CPU/wall profiles to `serverAddress` (`PYROSCOPE_ENABLED`) | `false` |
| `observability.profiling.serverAddress` | Pyroscope-compatible ingest endpoint, e.g. Grafana Alloy's `pyroscope.receive_http` (`PYROSCOPE_SERVER_ADDRESS`) | `""` |

**Logging Configuration:**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `observability.logging.format` | Log format (json or text) | `json` |
| `observability.logging.level` | Log level | `INFO` |
| `observability.logging.includeTraceContext` | Include trace IDs in logs | `true` |

**ServiceMonitor (Prometheus Operator):**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `serviceMonitor.enabled` | Create ServiceMonitor resource | `false` |
| `serviceMonitor.interval` | Scrape interval | `30s` |
| `serviceMonitor.scrapeTimeout` | Scrape timeout | `10s` |
| `serviceMonitor.labels` | Additional labels for ServiceMonitor | `{}` |

**PrometheusRule (Prometheus Operator):**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `prometheusRule.enabled` | Create PrometheusRule with alert rules | `false` |
| `prometheusRule.labels` | Additional labels for PrometheusRule | `{}` |

**Grafana Dashboards:**

| Parameter | Description | Default |
|-----------|-------------|---------|
| `dashboards.enabled` | Enable automatic dashboard provisioning | `false` |
| `dashboards.grafanaFolder` | Grafana folder name for dashboards | `Nextcloud MCP` |
| `dashboards.labels` | Additional labels for dashboard ConfigMap | `{}` |
| `dashboards.annotations` | Additional annotations for dashboard ConfigMap | `{}` |

When `dashboards.enabled` is `true`, a ConfigMap with the Grafana dashboard is created with the `grafana_dashboard: "1"` label. This enables automatic discovery by Grafana sidecar containers (commonly used with kube-prometheus-stack).

The dashboard provides comprehensive monitoring including:
- HTTP request metrics (RED pattern: Rate, Errors, Duration)
- MCP tool performance and errors
- Nextcloud API performance by app (notes, calendar, contacts, etc.)
- OAuth token operations and cache hit rates
- External dependency health (Nextcloud, Qdrant, Keycloak, Unstructured API)
- Vector sync processing pipeline (when enabled)

For manual import or more details, see `charts/nextcloud-mcp-server/dashboards/README.md`.

## Examples

### Example 1: Basic Auth with Ingress

```yaml
nextcloud:
  host: https://cloud.example.com

auth:
  mode: basic
  basic:
    username: admin
    password: secure-password

ingress:
  enabled: true
  className: nginx
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
  hosts:
    - host: mcp.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: mcp-tls
      hosts:
        - mcp.example.com

resources:
  limits:
    cpu: 2000m
    memory: 1Gi
  requests:
    cpu: 200m
    memory: 256Mi
```

### Example 2: Using Existing Secrets

#### Basic Auth with Existing Secret

Create a secret manually:

```bash
kubectl create secret generic nextcloud-credentials \
  --from-literal=username=myuser \
  --from-literal=password=mypassword
```

Then reference it in your values:

```yaml
nextcloud:
  host: https://cloud.example.com

auth:
  mode: basic
  basic:
    existingSecret: nextcloud-credentials
    usernameKey: username
    passwordKey: password
```

#### OAuth with Existing Secret (Pre-registered Client)

If you have a pre-registered OAuth client:

```bash
kubectl create secret generic nextcloud-oauth-creds \
  --from-literal=clientId=my-oauth-client-id \
  --from-literal=clientSecret=my-oauth-client-secret
```

Then reference it in your values:

```yaml
nextcloud:
  host: https://cloud.example.com
  # mcpServerUrl and publicIssuerUrl are optional!
  # If not set, mcpServerUrl defaults to ingress host or localhost
  # publicIssuerUrl defaults to nextcloud.host (only used for browser-accessible auth endpoint)

auth:
  mode: oauth
  oauth:
    existingSecret: nextcloud-oauth-creds
    clientIdKey: clientId
    clientSecretKey: clientSecret

ingress:
  enabled: true
  hosts:
    - host: mcp.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: mcp-tls
      hosts:
        - mcp.example.com
```

### Example 3: OAuth with Document Processing and Dynamic Client Registration

This example shows OAuth without pre-registered credentials (using DCR) and optional URL values:

```yaml
nextcloud:
  host: https://cloud.example.com
  # mcpServerUrl will automatically use ingress host (https://mcp.example.com)
  # publicIssuerUrl will automatically default to nextcloud.host (only used for browser-accessible auth endpoint)

auth:
  mode: oauth
  oauth:
    # No clientId/clientSecret - will use Dynamic Client Registration!

dataStorage:
  enabled: true
  storageClass: fast-ssd
  size: 200Mi

documentProcessing:
  defaultProcessor: unstructured
  unstructured:
    enabled: true
    apiUrl: http://unstructured-api:8000
    strategy: hi_res
    languages: eng,deu,fra

ingress:
  enabled: true
  className: nginx
  hosts:
    - host: mcp.example.com
      paths:
        - path: /
          pathType: Prefix
```

### Example 4: High Availability with Autoscaling

```yaml
replicaCount: 2

autoscaling:
  enabled: true
  minReplicas: 2
  maxReplicas: 20
  targetCPUUtilizationPercentage: 70
  targetMemoryUtilizationPercentage: 80

resources:
  limits:
    cpu: 2000m
    memory: 1Gi
  requests:
    cpu: 500m
    memory: 512Mi

affinity:
  podAntiAffinity:
    preferredDuringSchedulingIgnoredDuringExecution:
      - weight: 100
        podAffinityTerm:
          labelSelector:
            matchExpressions:
              - key: app.kubernetes.io/name
                operator: In
                values:
                  - nextcloud-mcp-server
          topologyKey: kubernetes.io/hostname
```

### Example 5: Semantic Search with Qdrant and Ollama

Deploy with vector search capabilities using embedded Qdrant and Ollama:

```yaml
nextcloud:
  host: https://cloud.example.com

auth:
  mode: basic
  basic:
    username: admin
    password: secure-password

# Enable semantic search
semanticSearch:
  enabled: true
  scanInterval: 1800  # Scan every 30 minutes
  processorWorkers: 5

# Deploy Qdrant as a subchart
qdrant:
  enabled: true
  persistence:
    size: 20Gi
    storageClass: fast-ssd
  resources:
    requests:
      cpu: 500m
      memory: 1Gi
    limits:
      cpu: 2000m
      memory: 4Gi

# Deploy Ollama as a subchart
ollama:
  enabled: true
  embeddingModel: nomic-embed-text
  persistentVolume:
    size: 30Gi
    storageClass: standard
  resources:
    requests:
      cpu: 1000m
      memory: 2Gi
    limits:
      cpu: 4000m
      memory: 8Gi
```

Or use an external Ollama instance:

```yaml
semanticSearch:
  enabled: true

qdrant:
  enabled: true

# Use external Ollama instead of deploying subchart
ollama:
  enabled: false
  url: "http://ollama.ai-services.svc.cluster.local:11434"
  embeddingModel: nomic-embed-text
```

Or use OpenAI for embeddings:

```yaml
semanticSearch:
  enabled: true

qdrant:
  enabled: true

# Use OpenAI instead of Ollama
openai:
  enabled: true
  apiKey: "sk-..."
  # Or use existing secret:
  # existingSecret: openai-api-key
  # secretKey: api-key
```

## Upgrading

### To upgrade an existing deployment:

```bash
# Update the repository
helm repo update

# Upgrade with your custom values
helm upgrade nextcloud-mcp nextcloud-mcp/nextcloud-mcp-server -f custom-values.yaml
```

### To upgrade with new values:

```bash
helm upgrade nextcloud-mcp nextcloud-mcp/nextcloud-mcp-server \
  --set resources.limits.memory=1Gi
```

### Enabling `apiSelectorComponent`

**Why.** The API Deployment's selector uses only the `app.kubernetes.io/name`
and `app.kubernetes.io/instance` labels, which the ingest-worker pods carry
too. When the API Deployment has an HPA (`autoscaling.enabled`) and a worker
Deployment has one as well (for example the HPA a KEDA ScaledObject creates),
both HPAs select the same pods. Kubernetes then reports `AmbiguousSelector` and
scales neither. `apiSelectorComponent: true` adds
`app.kubernetes.io/component: api` to the API selector so it matches only the
API pods.

**The selector is immutable.** A Deployment's `spec.selector` cannot be
changed in place, so the first `helm upgrade` (or Argo CD sync) with the value
on fails until the API Deployment is deleted and created again. The steps below
use `<release>-nextcloud-mcp-server` for the API Deployment name; check yours
with `kubectl get deployment -n <namespace>`.

**Low-downtime path (recommended).**

1. Switch the API to a rolling update that never removes a Ready pod first,
   and turn the value on, in the same values change:

   ```yaml
   apiSelectorComponent: true
   strategy:
     type: RollingUpdate
     rollingUpdate:
       maxUnavailable: 0
       maxSurge: 1
   ```

2. Delete only the Deployment object, leaving its ReplicaSet and pods serving
   traffic:

   ```bash
   kubectl delete deployment <release>-nextcloud-mcp-server -n <namespace> --cascade=orphan
   ```

3. Run the upgrade (or the Argo CD sync) with the new values.
4. Wait until the new API pod is Ready:

   ```bash
   kubectl rollout status deployment/<release>-nextcloud-mcp-server -n <namespace>
   ```

5. Check that the old ReplicaSet is gone or scaled to zero. The old pods
   already carry `component: api`, so the recreated Deployment is expected to
   adopt the old ReplicaSet and scale it down during the rollout. If it was
   left without an owner (no `ownerReferences`, pods still running), delete it:

   ```bash
   kubectl get replicaset -n <namespace> \
     -l app.kubernetes.io/name=nextcloud-mcp-server,app.kubernetes.io/instance=<release>,app.kubernetes.io/component=api \
     -o custom-columns=NAME:.metadata.name,DESIRED:.spec.replicas,READY:.status.readyReplicas,OWNER:.metadata.ownerReferences[0].name
   kubectl delete replicaset <old-replicaset> -n <namespace>
   ```

With the default `strategy.type: Recreate`, the same steps work, but the
rollout stops all old API pods before the new one starts, so the API is
briefly down. A plain `kubectl delete deployment` (without `--cascade=orphan`)
followed by the upgrade is the simpler fallback, with the API down until the
new pod is Ready.

**Deployment scaled to zero.** If the API Deployment has no running pods (for
example a suspended release), simply delete it without `--cascade=orphan`
before the upgrade.

## Uninstalling

```bash
helm uninstall nextcloud-mcp
```

**Note:** This will delete all resources including PVCs. If you want to preserve OAuth client data, backup the PVC before uninstalling.

## Troubleshooting

### Check pod status

```bash
kubectl get pods -l app.kubernetes.io/name=nextcloud-mcp-server
```

### View logs

```bash
kubectl logs -l app.kubernetes.io/name=nextcloud-mcp-server --tail=100 -f
```

### Check health endpoints

The application exposes health check endpoints for monitoring:

```bash
# Port forward to the service
kubectl port-forward svc/nextcloud-mcp 8000:8000

# Check liveness (if app is running)
curl http://localhost:8000/health/live

# Check readiness (if app is ready to serve traffic)
curl http://localhost:8000/health/ready
```

**Example responses:**

Liveness (always returns 200 if running):
```json
{
  "status": "alive",
  "mode": "basic"
}
```

Readiness (returns 200 if ready, 503 if not ready):
```json
{
  "status": "ready",
  "checks": {
    "nextcloud_configured": "ok",
    "auth_mode": "basic",
    "auth_configured": "ok"
  }
}
```

### Common Issues

1. **Connection refused to Nextcloud**
   - Verify `nextcloud.host` is accessible from the Kubernetes cluster
   - For OAuth mode: Ensure MCP server can reach OIDC discovery endpoints (token, JWKS, introspection, userinfo URLs)
   - Check network policies and firewall rules
   - Note: Do not use internal Docker hostnames (like `http://app:80`) for `nextcloud.host` - use externally resolvable URLs

2. **Authentication failures**
   - For basic auth: verify username/password are correct
   - For OAuth: check that OIDC app is properly configured

3. **Storage issues**
   - Verify the `dataStorage` PVC is bound: `kubectl get pvc`
   - Check storage class exists: `kubectl get storageclass`

4. **Resource constraints**
   - Increase memory limits if seeing OOM errors
   - Adjust CPU requests based on load

## Development: chart tests

Template-rendering tests live in `tests/` and run with
[helm-unittest](https://github.com/helm-unittest/helm-unittest). They render the
chart locally — no cluster, no release:

```bash
helm plugin install https://github.com/helm-unittest/helm-unittest --version v1.1.1 --verify=false
helm unittest charts/nextcloud-mcp-server
```

CI runs `helm lint`, `helm template` and this suite on every PR touching
`charts/**` (`.github/workflows/helm-test.yml`).

Note this is deliberately *not* the [chart test hook](https://helm.sh/docs/topics/chart_tests/)
pattern (`helm test` against an installed release). The failure mode this chart
actually has is bad *rendering* — an unbounded volume in the default topology, a
quantity suffix the API server rejects, a path guard that compares raw string
prefixes. All of those are visible from `helm template` alone, and a test hook
Pod would catch none of them. Add cases here when you add a value with real
semantics; each existing case corresponds to a bug that reached review.

## Security Considerations

1. **Secrets Management**: Consider using external secret management (e.g., Sealed Secrets, External Secrets Operator)
2. **TLS**: Always use TLS/HTTPS for production deployments
3. **Network Policies**: Restrict network access to necessary services only
4. **RBAC**: Review and customize ServiceAccount permissions as needed
5. **App Passwords**: For basic auth, use Nextcloud app passwords instead of main account passwords

## Support

- GitHub Issues: https://github.com/cbcoutinho/nextcloud-mcp-server/issues
- Documentation: https://github.com/cbcoutinho/nextcloud-mcp-server#readme

## License

This chart is licensed under AGPL-3.0, consistent with the Nextcloud MCP Server project.
