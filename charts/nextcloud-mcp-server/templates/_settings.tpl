{{/*
Generated dynaconf settings.toml body — the NON-SECRET, dataclass-backed config
that the app would otherwise receive as env vars. dynaconf precedence is
env var > settings.toml > app defaults, so per-deployment env/extraEnv still
overrides anything here. Secrets (DATABASE_URL, *_API_KEY, TOKEN_ENCRYPTION_KEY,
OIDC client creds, NEXTCLOUD_PASSWORD, WEBHOOK_SECRET) and per-pod/auth-coupled
operational env (MCP_ROLE, MCP_DEPLOYMENT_MODE, INGEST_QUEUE, the auth.mode
config, the qdrant/provider config that sits next to an API key) stay in
containerEnv — they're NOT emitted here.

TYPING IS LOAD-BEARING: the app does not coerce, and dynaconf preserves a TOML
scalar's type. Strings are quoted; bool/int/float are bare. Optionals keep their
{{ "{{- if/with }}" }} guard so an unset value is OMITTED (preserving the app's
None/default) rather than written as "".

Keys are uppercased (= the env-var names) — dynaconf is case-insensitive and the
app reads each via _dget("ENV_NAME").
*/}}
{{- define "nextcloud-mcp-server.generatedSettings" -}}
[default]
# Nextcloud connection (non-secret)
NEXTCLOUD_HOST = {{ .Values.nextcloud.host | quote }}
{{- if not .Values.nextcloud.verifySsl }}
NEXTCLOUD_VERIFY_SSL = false
{{- end }}
{{- with .Values.nextcloud.caBundle }}
NEXTCLOUD_CA_BUNDLE = {{ . | quote }}
{{- end }}
# Database (non-secret config; DATABASE_URL stays a Secret env).
# TLS is configured inside DATABASE_URL itself (e.g. ?sslmode=require) — the
# server passes the URL through verbatim (Model A, ADR-026), so there are no
# DATABASE_VERIFY_SSL / DATABASE_CA_BUNDLE settings any more
# (nextcloud-mcp-server >= 0.129.5).
{{- /* poolSize: 0 is intentionally omitted (it disables SQLAlchemy pooling and
       errors) — unlike maxOverflow below, where 0 (no overflow) is valid and so
       is emitted explicitly via the toString "0" guard. */}}
{{- if .Values.database.poolSize }}
DATABASE_POOL_SIZE = {{ .Values.database.poolSize }}
{{- end }}
{{- if (or (eq (toString .Values.database.maxOverflow) "0") .Values.database.maxOverflow) }}
DATABASE_MAX_OVERFLOW = {{ .Values.database.maxOverflow }}
{{- end }}
{{- if .Values.ingest.splitWorker }}
# Ingest worker (Deck #424): poll-only when behind a transaction-mode pooler.
# Only meaningful with the split worker (in-process/memory mode ignores it).
INGEST_LISTEN_NOTIFY = {{ .Values.ingest.listenNotify }}
{{- end }}
# Document chunking (always; used by the vector-sync processor)
DOCUMENT_CHUNK_SIZE = {{ .Values.documentChunking.chunkSize }}
DOCUMENT_CHUNK_OVERLAP = {{ .Values.documentChunking.chunkOverlap }}
# Tiered PDF extraction + OCR pipeline
DOCUMENT_TIER1_ENGINE = {{ .Values.documentPipeline.tier1Engine | quote }}
DOCUMENT_CLASSIFY_ENABLED = {{ .Values.documentPipeline.classifyEnabled }}
DOCUMENT_GLYPH_CORRUPTION_RATIO = {{ .Values.documentPipeline.glyphCorruptionRatio }}
DOCUMENT_PARSE_TIMEOUT_SECONDS = {{ .Values.documentPipeline.parseTimeoutSeconds }}
DOCUMENT_PARSE_MEM_LIMIT_MB = {{ .Values.documentPipeline.parseMemLimitMb }}
DOCUMENT_PARSE_PAGE_WINDOW = {{ .Values.documentPipeline.parsePageWindow }}
DOCUMENT_PARSE_PROCESS_SLOTS = {{ .Values.documentPipeline.parseProcessSlots }}
DOCUMENT_PDF_GRAPHICS_LIMIT = {{ .Values.documentPipeline.pdfGraphicsLimit }}
DOCUMENT_MARKDOWN_MAX_PAGES = {{ .Values.documentPipeline.markdownMaxPages }}
DOCUMENT_MAX_PDF_SIZE_MB = {{ .Values.documentPipeline.maxPdfSizeMb }}
DOCUMENT_STREAM_DOWNLOAD_ENABLED = {{ .Values.documentPipeline.streamDownloadEnabled }}
DOCUMENT_SPOOL_DIR = {{ .Values.documentPipeline.spoolDir | quote }}
DOCUMENT_OCR_ENABLED = {{ .Values.documentPipeline.ocr.enabled }}
{{- if .Values.documentPipeline.ocr.enabled }}
DOCUMENT_OCR_PROVIDER = {{ .Values.documentPipeline.ocr.provider | quote }}
DOCUMENT_OCR_MODEL = {{ .Values.documentPipeline.ocr.model | quote }}
DOCUMENT_OCR_TIMEOUT_SECONDS = {{ .Values.documentPipeline.ocr.timeoutSeconds }}
DOCUMENT_OCR_MODE = {{ .Values.documentPipeline.ocr.mode | quote }}
DOCUMENT_OCR_BATCH_POLL_SECONDS = {{ .Values.documentPipeline.ocr.batchPollSeconds }}
DOCUMENT_OCR_BATCH_MAX_WAIT_SECONDS = {{ .Values.documentPipeline.ocr.batchMaxWaitSeconds }}
DOCUMENT_OCR_MIN_TEXT_QUALITY = {{ .Values.documentPipeline.ocr.minTextQuality }}
DOCUMENT_OCR_PAGE_FRACTION = {{ .Values.documentPipeline.ocr.pageFraction }}
DOCUMENT_OCR_MIN_PAGE_CHARS = {{ .Values.documentPipeline.ocr.minPageChars }}
DOCUMENT_OCR_DETECT_SCANNED = {{ .Values.documentPipeline.ocr.detectScanned }}
{{- if .Values.documentPipeline.ocr.images }}
DOCUMENT_OCR_IMAGES = true
{{- end }}
{{- end }}
{{- with .Values.documentProcessing.collabora.url }}
# Legacy/ODF office formats via a shared Collabora Online (ADR-039)
COLLABORA_URL = {{ . | quote }}
COLLABORA_TIMEOUT_SECONDS = {{ $.Values.documentProcessing.collabora.timeoutSeconds }}
{{- end }}
# Semantic search / vector sync
ENABLE_SEMANTIC_SEARCH = {{ .Values.semanticSearch.enabled }}
{{- if .Values.semanticSearch.enabled }}
VECTOR_SYNC_SCAN_INTERVAL = {{ .Values.semanticSearch.scanInterval }}
VECTOR_SYNC_PROCESSOR_WORKERS = {{ .Values.semanticSearch.processorWorkers }}
VECTOR_SYNC_QUEUE_MAX_SIZE = {{ .Values.semanticSearch.queueMaxSize }}
{{- /* 0 (one request at a time) is a value; only empty means "server default" */}}
{{- $extraRequests := .Values.semanticSearch.embeddingExtraConcurrentRequests }}
{{- if not (or (kindIs "invalid" $extraRequests) (eq (toString $extraRequests) "")) }}
EMBEDDING_EXTRA_CONCURRENT_REQUESTS = {{ int $extraRequests }}
{{- end }}
{{- with .Values.semanticSearch.excludedTags }}
EXCLUDED_TAGS = {{ . | quote }}
{{- end }}
VECTOR_SYNC_TAG = {{ required "semanticSearch.vectorTag must be a non-empty Nextcloud tag name (the app rejects an empty VECTOR_SYNC_TAG)" .Values.semanticSearch.vectorTag | quote }}
VECTOR_SYNC_KEYWORD_TAG = {{ .Values.semanticSearch.keywordTag | quote }}
{{- /* Omitted when empty: the app reads an EMPTY list as "index nothing", so
       "" must mean "keep the app default", never be written through. */}}
{{- with .Values.semanticSearch.indexableMimeTypes }}
VECTOR_SYNC_INDEXABLE_MIME_TYPES = {{ . | quote }}
{{- end }}
SEARCH_RERANK_ENABLED = {{ .Values.semanticSearch.rerank.enabled }}
{{- if .Values.semanticSearch.rerank.enabled }}
SEARCH_RERANK_MODEL = {{ .Values.semanticSearch.rerank.model | quote }}
SEARCH_RERANK_POOL_SIZE = {{ .Values.semanticSearch.rerank.poolSize }}
SEARCH_RERANK_TIMEOUT_SECONDS = {{ .Values.semanticSearch.rerank.timeoutSeconds }}
SEARCH_RERANK_MAX_CONCURRENCY = {{ .Values.semanticSearch.rerank.maxConcurrency }}
{{- end }}
{{- with .Values.semanticSearch.imageEmbeddings }}
{{- if .model }}
IMAGE_EMBEDDING_MODEL = {{ .model | quote }}
{{- end }}
{{- if not (kindIs "invalid" .dimensions) }}
IMAGE_EMBEDDING_DIMENSIONS = {{ int .dimensions }}
{{- end }}
{{- if not (kindIs "invalid" .scoreThreshold) }}
IMAGE_SEARCH_SCORE_THRESHOLD = {{ float64 .scoreThreshold }}
{{- end }}
{{- if not (kindIs "invalid" .maxSourceBytes) }}
IMAGE_EMBEDDING_MAX_SOURCE_BYTES = {{ int64 .maxSourceBytes }}
{{- end }}
{{- end }}
SAR_ENABLED = {{ .Values.semanticSearch.sar.enabled }}
{{- if .Values.semanticSearch.sar.enabled }}
NER_MODEL = {{ .Values.semanticSearch.sar.ner.model | quote }}
NER_TIMEOUT_SECONDS = {{ .Values.semanticSearch.sar.ner.timeoutSeconds }}
NER_BATCH_SIZE = {{ .Values.semanticSearch.sar.ner.batchSize }}
NER_THRESHOLD = {{ .Values.semanticSearch.sar.ner.threshold }}
{{- end }}
{{- end }}
# Observability
METRICS_ENABLED = {{ .Values.observability.metrics.enabled }}
METRICS_PORT = {{ .Values.observability.metrics.port }}
{{- if .Values.observability.tracing.enabled }}
OTEL_EXPORTER_OTLP_ENDPOINT = {{ .Values.observability.tracing.endpoint | quote }}
OTEL_EXPORTER_VERIFY_SSL = {{ .Values.observability.tracing.verifySsl }}
OTEL_SERVICE_NAME = {{ .Values.observability.tracing.serviceName | quote }}
OTEL_TRACES_SAMPLER = {{ .Values.observability.tracing.sampler | quote }}
OTEL_TRACES_SAMPLER_ARG = {{ .Values.observability.tracing.samplingRate }}
{{- end }}
{{- if .Values.observability.profiling.enabled }}
PYROSCOPE_ENABLED = {{ .Values.observability.profiling.enabled }}
PYROSCOPE_SERVER_ADDRESS = {{ .Values.observability.profiling.serverAddress | quote }}
{{- end }}
LOG_FORMAT = {{ .Values.observability.logging.format | quote }}
LOG_LEVEL = {{ .Values.observability.logging.level | quote }}
LOG_INCLUDE_TRACE_CONTEXT = {{ .Values.observability.logging.includeTraceContext }}
{{- /* Optional: unset must stay unset so the app keeps uvicorn's own resolution
       (127.0.0.1 only). Emitting "" here would be read as an empty trust list,
       not as "default". */}}
{{- with .Values.mcp.forwardedAllowIps }}
# Reverse-proxy trust list; also what the OAuth DCR rate limiter buckets on.
FORWARDED_ALLOW_IPS = {{ . | quote }}
{{- end }}
{{- with .Values.settings.content }}

# --- operator-supplied extra settings (.Values.settings.content) ---
{{ . | trim }}
{{- end }}
{{- end -}}
