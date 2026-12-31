{{/*
Expand the name of the chart.
*/}}
{{- define "nextcloud-mcp-server.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "nextcloud-mcp-server.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "nextcloud-mcp-server.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "nextcloud-mcp-server.labels" -}}
helm.sh/chart: {{ include "nextcloud-mcp-server.chart" . }}
{{ include "nextcloud-mcp-server.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "nextcloud-mcp-server.selectorLabels" -}}
app.kubernetes.io/name: {{ include "nextcloud-mcp-server.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "nextcloud-mcp-server.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "nextcloud-mcp-server.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the name of the secret to use for basic auth
*/}}
{{- define "nextcloud-mcp-server.basicAuthSecretName" -}}
{{- if .Values.auth.basic.existingSecret }}
{{- .Values.auth.basic.existingSecret }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-basic-auth
{{- end }}
{{- end }}

{{/*
Create the name of the secret to use for multi-user basic auth
*/}}
{{- define "nextcloud-mcp-server.multiUserBasicSecretName" -}}
{{- if .Values.auth.multiUserBasic.existingSecret }}
{{- .Values.auth.multiUserBasic.existingSecret }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-multi-user-basic
{{- end }}
{{- end }}

{{/*
Create the name of the PVC to use for multi-user basic token storage
*/}}
{{- define "nextcloud-mcp-server.multiUserBasicPvcName" -}}
{{- if .Values.auth.multiUserBasic.persistence.existingClaim }}
{{- .Values.auth.multiUserBasic.persistence.existingClaim }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-token-storage
{{- end }}
{{- end }}

{{/*
Create the name of the secret to use for OAuth
*/}}
{{- define "nextcloud-mcp-server.oauthSecretName" -}}
{{- if .Values.auth.oauth.existingSecret }}
{{- .Values.auth.oauth.existingSecret }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-oauth
{{- end }}
{{- end }}

{{/*
Create the name of the secret to use for Login Flow v2
*/}}
{{- define "nextcloud-mcp-server.loginFlowSecretName" -}}
{{- if .Values.auth.loginFlow.existingSecret }}
{{- .Values.auth.loginFlow.existingSecret }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-login-flow
{{- end }}
{{- end }}

{{/*
Create the name of the Secret to use for Login Flow v2 OIDC client creds.
Falls back to loginFlowSecretName when oidcExistingSecret is not set, so the
common case (single Secret holding both token-encryption-key and OIDC creds)
just works. Override `oidcExistingSecret` to point at a separate Secret
provisioned by a different controller.
*/}}
{{- define "nextcloud-mcp-server.loginFlowOidcSecretName" -}}
{{- if .Values.auth.loginFlow.oidcExistingSecret }}
{{- .Values.auth.loginFlow.oidcExistingSecret }}
{{- else }}
{{- include "nextcloud-mcp-server.loginFlowSecretName" . }}
{{- end }}
{{- end }}

{{/*
Create the name of the PVC to use for Qdrant local persistent storage
*/}}
{{- define "nextcloud-mcp-server.qdrantPvcName" -}}
{{- if .Values.qdrant.localPersistence.existingClaim }}
{{- .Values.qdrant.localPersistence.existingClaim }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-qdrant-data
{{- end }}
{{- end }}

{{/*
Create the name of the PVC to use for /app/data storage
*/}}
{{- define "nextcloud-mcp-server.dataStoragePvcName" -}}
{{- if .Values.dataStorage.existingClaim }}
{{- .Values.dataStorage.existingClaim }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-data-storage
{{- end }}
{{- end }}

{{/*
Create the name of the secret to use for Qdrant sidecar API key
*/}}
{{- define "nextcloud-mcp-server.qdrantSidecarSecretName" -}}
{{- if .Values.qdrant.sidecar.existingSecret }}
{{- .Values.qdrant.sidecar.existingSecret }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-qdrant-sidecar
{{- end }}
{{- end }}

{{/*
Create the name of the secret to use for the webhook delivery secret
*/}}
{{- define "nextcloud-mcp-server.webhookSecretName" -}}
{{- if .Values.webhooks.existingSecret }}
{{- .Values.webhooks.existingSecret }}
{{- else }}
{{- include "nextcloud-mcp-server.fullname" . }}-webhook
{{- end }}
{{- end }}

{{/*
Determine if data storage PVC should be enabled (backward compatible)
Checks new dataStorage.enabled OR legacy persistence configs.

ADR-026 follow-up: when the operator wires `database.url` /
`database.existingSecret`, the MCP server stops writing tokens to
the local tokens.db and the data-storage PVC is dead weight. Skip
the auth-mode-driven auto-enable in that case (the explicit
`dataStorage.enabled: true` path still wins, in case someone is
running the database backend AND wants on-disk space for, say,
attachment caching). qdrant.mode sidecar/persistent still pin
data-storage on regardless — that data lives outside the
database backend.
*/}}
{{- define "nextcloud-mcp-server.dataStorageEnabled" -}}
{{- $dbConfigured := or .Values.database.url .Values.database.existingSecret -}}
{{- if .Values.dataStorage.enabled -}}
true
{{- else if and (eq .Values.auth.mode "multi-user-basic") .Values.auth.multiUserBasic.enableOfflineAccess .Values.auth.multiUserBasic.persistence.enabled (not $dbConfigured) -}}
true
{{- else if and (eq .Values.auth.mode "login-flow") (not $dbConfigured) -}}
true
{{- else if and (eq (include "nextcloud-mcp-server.qdrantMode" .) "persistent") .Values.qdrant.localPersistence.enabled -}}
true
{{- else if eq (include "nextcloud-mcp-server.qdrantMode" .) "sidecar" -}}
true
{{- else if hasPrefix "/app/data/" (printf "%s/" (include "nextcloud-mcp-server.lanceLocalPath" .)) -}}
true
{{- else -}}
false
{{- end -}}
{{- end }}

{{/*
Check if legacy multi-user-basic persistence config is being used
*/}}
{{- define "nextcloud-mcp-server.legacyMultiUserBasicPersistence" -}}
{{- if and (eq .Values.auth.mode "multi-user-basic") .Values.auth.multiUserBasic.enableOfflineAccess .Values.auth.multiUserBasic.persistence.enabled (not .Values.dataStorage.enabled) -}}
true
{{- else -}}
false
{{- end -}}
{{- end }}

{{/*
Check if legacy qdrant persistence config is being used
*/}}
{{- define "nextcloud-mcp-server.legacyQdrantPersistence" -}}
{{- if and (eq (include "nextcloud-mcp-server.qdrantMode" .) "persistent") .Values.qdrant.localPersistence.enabled (not .Values.dataStorage.enabled) -}}
true
{{- else -}}
false
{{- end -}}
{{- end }}

{{/*
Return the MCP server port
*/}}
{{- define "nextcloud-mcp-server.port" -}}
{{- .Values.mcp.port }}
{{- end }}

{{/*
Return the image tag: .Values.image.tag when set and non-empty, otherwise the
chart appVersion. Used by the API and every ingest worker Deployment.
*/}}
{{- define "nextcloud-mcp-server.imageTag" -}}
{{- .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{/*
Return the public issuer URL for OAuth
Defaults to nextcloud.host if not specified
*/}}
{{- define "nextcloud-mcp-server.publicIssuerUrl" -}}
{{- if .Values.nextcloud.publicIssuerUrl }}
{{- .Values.nextcloud.publicIssuerUrl }}
{{- else }}
{{- .Values.nextcloud.host }}
{{- end }}
{{- end }}

{{/*
Return the MCP server URL for OAuth callbacks
If not specified:
  - Uses ingress host if ingress is enabled
  - Otherwise defaults to http://localhost:8000 (for port-forward setups)
*/}}
{{- define "nextcloud-mcp-server.mcpServerUrl" -}}
{{- if .Values.nextcloud.mcpServerUrl }}
{{- .Values.nextcloud.mcpServerUrl }}
{{- else if .Values.ingress.enabled }}
{{- $host := index .Values.ingress.hosts 0 }}
{{- if .Values.ingress.tls }}
{{- printf "https://%s" $host.host }}
{{- else }}
{{- printf "http://%s" $host.host }}
{{- end }}
{{- else }}
{{- printf "http://localhost:%d" (int .Values.mcp.port) }}
{{- end }}
{{- end }}

{{/*
Fail fast when documentPipeline.spoolDir has no writable mount behind it.

The chart mounts one writable volume, at /tmp, and both pods run with
readOnlyRootFilesystem: true. /tmp must stay mounted there regardless of
spoolDir -- the app also uses tempfile.gettempdir() for pdf-image extraction,
bbox/highlight scratch dirs and the ephemeral token DB, so relocating that mount
to follow spoolDir would break those instead.

So a custom spoolDir is a bring-your-own-volume feature: the user supplies a
volume + volumeMount covering it via .Values.volumes/.Values.volumeMounts.
Without one, every spool write fails against the read-only rootfs at runtime.
Catch it at template time with an actionable message instead.
*/}}
{{- define "nextcloud-mcp-server.validateSpoolDir" -}}
{{- $spool := trimSuffix "/" .Values.documentPipeline.spoolDir -}}
{{- /* Candidates: the chart's own always-mounted /tmp, plus any extra mounts
       the user supplied. Seeding /tmp here rather than special-casing it keeps
       ONE comparison for every candidate -- an exact-match special case missed
       subdirectories of /tmp, which are covered and writable. */ -}}
{{- $mounts := list "/tmp" -}}
{{- range .Values.volumeMounts -}}
  {{- $mounts = append $mounts .mountPath -}}
{{- end -}}
{{- $covered := false -}}
{{- range $mounts -}}
  {{- /* Path-boundary comparison, not a raw string prefix: a mount at /data
         must not "cover" a spoolDir of /database. Trailing slashes trimmed so
         `/spool/` and `/spool` behave identically. */ -}}
  {{- $mount := trimSuffix "/" . -}}
  {{- if or (eq $mount $spool) (hasPrefix (printf "%s/" $mount) (printf "%s/" $spool)) -}}
    {{- $covered = true -}}
  {{- end -}}
{{- end -}}
{{- if not $covered -}}
  {{- fail (printf "documentPipeline.spoolDir is %s but no volumeMount covers it. The chart only mounts a writable volume at /tmp and the pods run with readOnlyRootFilesystem, so spool writes would fail at runtime. Either point spoolDir at /tmp (or a path under it), or add a volume + volumeMount covering %s via .Values.volumes and .Values.volumeMounts." $spool $spool) -}}
{{- end -}}
{{- end -}}

{{/*
The /tmp volume, which backs the ingest spool (documentPipeline.spoolDir).

Used by BOTH the api and ingest-worker pods: with ingest.splitWorker false (the
default) the API pod processes documents in-process and spools to its own /tmp,
so bounding only the worker would leave the default topology unbounded.

This emptyDir lives on the node's root filesystem, shared with container images,
logs and other pods' scratch, so an unbounded spool competes with the kubelet
itself. An empty spoolSizeLimit preserves the previous unbounded behaviour.
*/}}
{{- define "nextcloud-mcp-server.spoolVolume" -}}
- name: tmp
  {{- with .Values.documentPipeline.spoolSizeLimit }}
  emptyDir:
    sizeLimit: {{ . }}
  {{- else }}
  emptyDir: {}
  {{- end }}
{{- end -}}

{{/*
Settings volume + mount for the generated dynaconf settings.toml ConfigMap.
Always rendered unconditionally (no call-site guard) — the ConfigMap always
exists and both the api and ingest-worker pods always mount it.
*/}}
{{- define "nextcloud-mcp-server.settingsVolume" -}}
- name: app-settings
  configMap:
    name: {{ include "nextcloud-mcp-server.fullname" . }}-settings
{{- end -}}

{{- define "nextcloud-mcp-server.settingsVolumeMount" -}}
- name: app-settings
  # subPath mounts only the settings.toml file, so it does NOT shadow anything
  # else at mountPath. subPath mounts don't get live ConfigMap updates, but the
  # checksum/configmap-settings pod annotation rolls the pods on change anyway.
  mountPath: {{ printf "%s/settings.toml" (.Values.settings.mountPath | trimSuffix "/") }}
  subPath: settings.toml
  readOnly: true
{{- end -}}

{{/*
Shared container env for the API Deployment and the ingest worker Deployment.
INGEST_QUEUE and MCP_ROLE are layered on per-Deployment by the caller.

This is the env BOTH roles read. The API-only half — the OAuth/OIDC
server-leg config the worker never touches — lives in `apiOnlyEnv` below and is
included by templates/deployment.yaml alone (Deck #1026). What stays here is
what the worker's own client path needs: MCP_DEPLOYMENT_MODE (its
`_resolve_client` calls `detect_auth_mode`), TOKEN_STORAGE_DB /
TOKEN_ENCRYPTION_KEY (it decrypts the stored app password to fetch documents as
the owning user), the single-user BasicAuth credentials, DATABASE_URL, and the
storage/embedding/processing config.
*/}}
{{- define "nextcloud-mcp-server.containerEnv" }}
            # The generated dynaconf settings.toml carries the NON-SECRET config
            # (see templates/_settings.tpl); only secrets + per-pod/auth-coupled
            # vars are injected as env below. env still overrides the file.
            - name: NEXTCLOUD_MCP_SETTINGS_FILE
              value: {{ printf "%s/settings.toml" (.Values.settings.mountPath | trimSuffix "/") | quote }}
            # Pod identity via the downward API. One Tempo/Pyroscope stack
            # aggregates every tenant, and traces + profiles carried no
            # namespace at all, so a span or profile could not be attributed to
            # a tenant. Metrics and logs already get `namespace` from the
            # Prometheus/Loki Kubernetes service discovery; these make traces
            # and profiles match that convention (Deck #48).
            #
            # OTEL_RESOURCE_ATTRIBUTES needs no application code: the OTel SDK's
            # env resource detector folds it into the Resource, so EVERY span
            # gets it -- including the background/ingest spans an HTTP
            # middleware never sees. The profiler reads POD_NAMESPACE/POD_NAME
            # directly (Alloy's pyroscope.receive_http cannot know which pod
            # pushed to it, so the tags must come from the process itself).
            - name: POD_NAMESPACE
              valueFrom:
                fieldRef:
                  fieldPath: metadata.namespace
            - name: POD_NAME
              valueFrom:
                fieldRef:
                  fieldPath: metadata.name
            - name: OTEL_RESOURCE_ATTRIBUTES
              value: "k8s.namespace.name=$(POD_NAMESPACE),k8s.pod.name=$(POD_NAME)"
            {{- if or .Values.database.url .Values.database.existingSecret }}
            # Centralized database backend (ADR-026). DATABASE_URL is a SECRET
            # (the non-secret database.* config is in the generated settings.toml).
            - name: DATABASE_URL
              {{- if .Values.database.existingSecret }}
              valueFrom:
                secretKeyRef:
                  name: {{ .Values.database.existingSecret | quote }}
                  key: {{ .Values.database.existingSecretKey | quote }}
              {{- else }}
              value: {{ .Values.database.url | quote }}
              {{- end }}
            {{- end }}
            {{- if eq .Values.auth.mode "basic" }}
            # Basic auth mode (single-user). MCP_DEPLOYMENT_MODE is the
            # single source of truth for the server's auth flow (ADR-022);
            # being explicit here matches the loud-fail behaviour in
            # nextcloud_mcp_server.config.__post_init__ that rejects the
            # legacy ENABLE_* env vars.
            - name: MCP_DEPLOYMENT_MODE
              value: "single_user_basic"
            - name: NEXTCLOUD_USERNAME
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.basicAuthSecretName" . }}
                  key: {{ .Values.auth.basic.usernameKey }}
            - name: NEXTCLOUD_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.basicAuthSecretName" . }}
                  key: {{ .Values.auth.basic.passwordKey }}
            {{- else if eq .Values.auth.mode "multi-user-basic" }}
            # Multi-user BasicAuth mode (pass-through). Replaces the
            # legacy ENABLE_MULTI_USER_BASIC_AUTH env var that the server
            # now loud-fails on (ADR-022 follow-up).
            - name: MCP_DEPLOYMENT_MODE
              value: "multi_user_basic"
            {{- if .Values.auth.multiUserBasic.enableOfflineAccess }}
            # Background operations with app passwords (replaces deprecated ENABLE_OFFLINE_ACCESS)
            - name: ENABLE_BACKGROUND_OPERATIONS
              value: "true"
            - name: TOKEN_STORAGE_DB
              value: {{ .Values.auth.multiUserBasic.tokenStorageDb | quote }}
            - name: TOKEN_ENCRYPTION_KEY
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.multiUserBasicSecretName" . }}
                  key: {{ .Values.auth.multiUserBasic.tokenEncryptionKeyKey }}
            {{- end }}
            {{- else if eq .Values.auth.mode "login-flow" }}
            # Login Flow v2 mode (ADR-022). Replaces the legacy
            # ENABLE_LOGIN_FLOW env var that the server now loud-fails
            # on if set to a truthy value.
            - name: MCP_DEPLOYMENT_MODE
              value: "login_flow"
            - name: TOKEN_STORAGE_DB
              value: {{ .Values.auth.loginFlow.tokenStorageDb | quote }}
            - name: TOKEN_ENCRYPTION_KEY
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.loginFlowSecretName" . }}
                  key: {{ .Values.auth.loginFlow.tokenEncryptionKeyKey }}
            {{- end }}
            {{- $dp := .Values.documentProcessing }}
            {{- if or $dp.unstructured.enabled $dp.tesseract.enabled $dp.custom.enabled }}
            # Document processing. App >= 0.151.0 has no master switch: each
            # optional processor registers from its own ENABLE_* flag, so these
            # are emitted whenever any one of them is on.
            - name: DOCUMENT_PROCESSOR
              value: {{ .Values.documentProcessing.defaultProcessor | quote }}
            - name: PROGRESS_INTERVAL
              value: {{ .Values.documentProcessing.progressInterval | quote }}
            {{- end }}
            {{- if .Values.documentProcessing.unstructured.enabled }}
            - name: ENABLE_UNSTRUCTURED
              value: "true"
            - name: UNSTRUCTURED_API_URL
              value: {{ .Values.documentProcessing.unstructured.apiUrl | quote }}
            - name: UNSTRUCTURED_TIMEOUT
              value: {{ .Values.documentProcessing.unstructured.timeout | quote }}
            - name: UNSTRUCTURED_STRATEGY
              value: {{ .Values.documentProcessing.unstructured.strategy | quote }}
            - name: UNSTRUCTURED_LANGUAGES
              value: {{ .Values.documentProcessing.unstructured.languages | quote }}
            {{- end }}
            {{- if .Values.documentProcessing.tesseract.enabled }}
            - name: ENABLE_TESSERACT
              value: "true"
            {{- if .Values.documentProcessing.tesseract.cmd }}
            - name: TESSERACT_CMD
              value: {{ .Values.documentProcessing.tesseract.cmd | quote }}
            {{- end }}
            - name: TESSERACT_LANG
              value: {{ .Values.documentProcessing.tesseract.lang | quote }}
            {{- end }}
            {{- if .Values.documentProcessing.custom.enabled }}
            - name: ENABLE_CUSTOM_PROCESSOR
              value: "true"
            - name: CUSTOM_PROCESSOR_NAME
              value: {{ .Values.documentProcessing.custom.name | quote }}
            - name: CUSTOM_PROCESSOR_URL
              value: {{ .Values.documentProcessing.custom.url | quote }}
            {{- if .Values.documentProcessing.custom.apiKey }}
            - name: CUSTOM_PROCESSOR_API_KEY
              value: {{ .Values.documentProcessing.custom.apiKey | quote }}
            {{- end }}
            - name: CUSTOM_PROCESSOR_TIMEOUT
              value: {{ .Values.documentProcessing.custom.timeout | quote }}
            - name: CUSTOM_PROCESSOR_TYPES
              value: {{ .Values.documentProcessing.custom.types | quote }}
            {{- end }}
            {{- include "nextcloud-mcp-server.validateVectorStore" . }}
            {{- if eq .Values.vectorStore.backend "lance" }}
            # Lance vector store. QDRANT_COLLECTION below names its table.
            {{- include "nextcloud-mcp-server.lanceEnv" . | nindent 12 }}
            {{- else }}
            # Qdrant Vector Database
            {{- if eq (include "nextcloud-mcp-server.qdrantMode" .) "network" }}
            # Network mode: Use dedicated Qdrant service
            {{- if .Values.qdrant.networkMode.deploySubchart }}
            - name: QDRANT_URL
              value: "http://{{ .Release.Name }}-qdrant:6333"
            {{- else if .Values.qdrant.networkMode.externalUrl }}
            - name: QDRANT_URL
              value: {{ .Values.qdrant.networkMode.externalUrl | quote }}
            {{- end }}
            {{- if or .Values.qdrant.networkMode.apiKey .Values.qdrant.networkMode.existingSecret }}
            - name: QDRANT_API_KEY
              valueFrom:
                secretKeyRef:
                  name: {{ .Values.qdrant.networkMode.existingSecret | default (printf "%s-qdrant" .Release.Name) }}
                  key: {{ .Values.qdrant.networkMode.secretKey }}
            {{- end }}
            {{- else if eq (include "nextcloud-mcp-server.qdrantMode" .) "sidecar" }}
            # Sidecar mode: Qdrant runs in the same pod, reachable on localhost
            - name: QDRANT_URL
              value: "http://localhost:6333"
            {{- if or .Values.qdrant.sidecar.apiKey .Values.qdrant.sidecar.existingSecret }}
            - name: QDRANT_API_KEY
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.qdrantSidecarSecretName" . }}
                  key: {{ .Values.qdrant.sidecar.secretKey }}
            {{- end }}
            {{- else if eq (include "nextcloud-mcp-server.qdrantMode" .) "persistent" }}
            # Persistent local mode: File-based storage
            - name: QDRANT_LOCATION
              value: {{ .Values.qdrant.localPersistence.dataPath | quote }}
            {{- else }}
            # In-memory mode (default): Ephemeral storage
            - name: QDRANT_LOCATION
              value: ":memory:"
            {{- end }}
            {{- end }}
            - name: QDRANT_COLLECTION
              value: {{ .Values.qdrant.collection | quote }}
            # Ollama Embedding Service
            {{- if or .Values.ollama.enabled .Values.ollama.url }}
            - name: OLLAMA_BASE_URL
              value: {{ .Values.ollama.url | default (printf "http://%s-ollama:11434" .Release.Name) | quote }}
            - name: OLLAMA_EMBEDDING_MODEL
              value: {{ .Values.ollama.embeddingModel | quote }}
            - name: OLLAMA_VERIFY_SSL
              value: {{ .Values.ollama.verifySsl | quote }}
            {{- end }}
            # OpenAI Embedding Provider (alternative to Ollama)
            {{- if .Values.openai.enabled }}
            - name: OPENAI_API_KEY
              valueFrom:
                secretKeyRef:
                  name: {{ .Values.openai.existingSecret | default (printf "%s-openai" (include "nextcloud-mcp-server.fullname" .)) }}
                  key: {{ .Values.openai.secretKey }}
            {{- if .Values.openai.baseUrl }}
            - name: OPENAI_BASE_URL
              value: {{ .Values.openai.baseUrl | quote }}
            {{- end }}
            {{- end }}
            # Mistral Embedding Provider (first-class, distinct from OpenAI)
            {{- if .Values.mistral.enabled }}
            - name: MISTRAL_API_KEY
              valueFrom:
                secretKeyRef:
                  name: {{ .Values.mistral.existingSecret | default (printf "%s-mistral" (include "nextcloud-mcp-server.fullname" .)) }}
                  key: {{ .Values.mistral.secretKey }}
            {{- if .Values.mistral.embeddingModel }}
            - name: MISTRAL_EMBEDDING_MODEL
              value: {{ .Values.mistral.embeddingModel | quote }}
            {{- end }}
            {{- if .Values.mistral.baseUrl }}
            - name: MISTRAL_BASE_URL
              value: {{ .Values.mistral.baseUrl | quote }}
            {{- end }}
            {{- end }}
            {{- with .Values.extraEnv }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
{{- end }}

{{/*
API-only container env: the OAuth/OIDC SERVER leg (Deck #1026).

Included by templates/deployment.yaml only. Every var here is read exclusively
by code that runs under uvicorn — `app.py`'s `setup_oauth_config`, the
`auth/*_routes.py` handlers, `/api/v1/status`, and the Astrolabe link builder in
`server/semantic.py`. The ingest worker CLI never starts that stack: it resolves
its Nextcloud client from the app password in the database
(`_resolve_client` -> `get_user_client_basic_auth`), which needs
MCP_DEPLOYMENT_MODE + TOKEN_* + NEXTCLOUD_HOST and nothing from this block.

So a worker Pod that carried these gained no capability — it only mounted the
OIDC client Secret it has no use for, and rolled on every OAuth-side change.

The auth-mode chain is duplicated from containerEnv rather than parameterised
with a role flag: the alternative threads a merged context through the shared
helper and rewrites every `.Values` reference in it, for a much larger diff than
these six lines of `if`.
*/}}
{{- define "nextcloud-mcp-server.apiOnlyEnv" }}
            {{- if eq .Values.auth.mode "multi-user-basic" }}
            - name: NEXTCLOUD_MCP_SERVER_URL
              value: {{ include "nextcloud-mcp-server.mcpServerUrl" . | quote }}
            - name: NEXTCLOUD_PUBLIC_ISSUER_URL
              value: {{ include "nextcloud-mcp-server.publicIssuerUrl" . | quote }}
            {{- if .Values.auth.multiUserBasic.enableOfflineAccess }}
            - name: NEXTCLOUD_OIDC_SCOPES
              value: {{ .Values.auth.multiUserBasic.scopes | quote }}
            {{- if or .Values.auth.multiUserBasic.clientId .Values.auth.multiUserBasic.existingSecret }}
            # Static OAuth credentials (optional - uses DCR if not provided)
            - name: NEXTCLOUD_OIDC_CLIENT_ID
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.multiUserBasicSecretName" . }}
                  key: {{ .Values.auth.multiUserBasic.clientIdKey }}
            - name: NEXTCLOUD_OIDC_CLIENT_SECRET
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.multiUserBasicSecretName" . }}
                  key: {{ .Values.auth.multiUserBasic.clientSecretKey }}
            {{- end }}
            {{- end }}
            {{- else if eq .Values.auth.mode "oauth" }}
            # OAuth mode
            - name: NEXTCLOUD_MCP_SERVER_URL
              value: {{ include "nextcloud-mcp-server.mcpServerUrl" . | quote }}
            - name: NEXTCLOUD_PUBLIC_ISSUER_URL
              value: {{ include "nextcloud-mcp-server.publicIssuerUrl" . | quote }}
            - name: NEXTCLOUD_OIDC_SCOPES
              value: {{ .Values.auth.oauth.scopes | quote }}
            {{- if or .Values.auth.oauth.clientId .Values.auth.oauth.existingSecret }}
            - name: NEXTCLOUD_OIDC_CLIENT_ID
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.oauthSecretName" . }}
                  key: {{ .Values.auth.oauth.clientIdKey }}
            - name: NEXTCLOUD_OIDC_CLIENT_SECRET
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.oauthSecretName" . }}
                  key: {{ .Values.auth.oauth.clientSecretKey }}
            {{- end }}
            {{- else if eq .Values.auth.mode "login-flow" }}
            - name: NEXTCLOUD_MCP_SERVER_URL
              value: {{ include "nextcloud-mcp-server.mcpServerUrl" . | quote }}
            - name: NEXTCLOUD_PUBLIC_ISSUER_URL
              value: {{ include "nextcloud-mcp-server.publicIssuerUrl" . | quote }}
            {{- if or .Values.auth.loginFlow.clientId .Values.auth.loginFlow.oidcExistingSecret }}
            # OIDC client creds. The MCP-client ↔ MCP-server leg uses
            # OAuth/OIDC; the server's setup_oauth_config requires
            # NEXTCLOUD_OIDC_CLIENT_ID / _SECRET unless the OIDC provider
            # supports Dynamic Client Registration. Set clientId (inline)
            # or oidcExistingSecret to opt in. Static-creds users where
            # token-encryption-key + OIDC creds live in one Secret should
            # set both `existingSecret` and `oidcExistingSecret` to that
            # Secret name.
            - name: NEXTCLOUD_OIDC_CLIENT_ID
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.loginFlowOidcSecretName" . }}
                  key: {{ .Values.auth.loginFlow.clientIdKey }}
            - name: NEXTCLOUD_OIDC_CLIENT_SECRET
              valueFrom:
                secretKeyRef:
                  name: {{ include "nextcloud-mcp-server.loginFlowOidcSecretName" . }}
                  key: {{ .Values.auth.loginFlow.clientSecretKey }}
            {{- end }}
            {{- end }}
            {{- with .Values.auth.oidc.discoveryUrl }}
            # OIDC discovery URL advertised to MCP clients via /api/v1/status
            # so they can skip their own localhost-based discovery fallback.
            - name: OIDC_DISCOVERY_URL
              value: {{ . | quote }}
            {{- end }}
            {{- with .Values.extraEnvApi }}
            # API-only extra env. The shared `extraEnv` above lands on both
            # roles; put anything the worker has no use for here (e.g. the
            # management-API / MCP-client allowlists) so it stops rolling and
            # over-privileging worker Pods.
            {{- toYaml . | nindent 12 }}
            {{- end }}
{{- end }}

{{/*
qdrant.mode, or "" when another vector store is selected. Every template that
renders something for Qdrant asks this, so `vectorStore.backend: lance` leaves
no Qdrant sidecar, volume, port or secret behind.
*/}}
{{- define "nextcloud-mcp-server.qdrantMode" -}}
{{- if eq .Values.vectorStore.backend "qdrant" -}}{{ .Values.qdrant.mode }}{{- end -}}
{{- end }}

{{/*
The local folder of the Lance table, or "" for Qdrant and for s3:// tables.
*/}}
{{- define "nextcloud-mcp-server.lanceLocalPath" -}}
{{- $uri := .Values.vectorStore.lance.tableUri | default "" -}}
{{- if and (eq .Values.vectorStore.backend "lance") (not (hasPrefix "s3://" (lower $uri))) -}}
{{- trimPrefix "file://" $uri | trimSuffix "/" -}}
{{- end -}}
{{- end }}

{{/*
"true" when the Lance maintenance CronJob is rendered. With Qdrant the switch does
nothing, so shared values files can leave it on.
*/}}
{{- define "nextcloud-mcp-server.lanceMaintenanceJob" -}}
{{- and (eq .Values.vectorStore.backend "lance") .Values.vectorStore.lance.maintenanceJob.enabled -}}
{{- end }}

{{/*
Fail at render time on vector store values the server would refuse, or that
would lose the index.
*/}}
{{- define "nextcloud-mcp-server.validateVectorStore" -}}
{{- $vs := .Values.vectorStore -}}
{{- if not (has $vs.backend (list "qdrant" "lance")) -}}
  {{- fail (printf "vectorStore.backend must be qdrant or lance, got %q" (toString $vs.backend)) -}}
{{- end -}}
{{- if eq $vs.backend "lance" -}}
  {{- $l := $vs.lance -}}
  {{- if not $l.tableUri -}}
    {{- fail "vectorStore.backend is lance: set vectorStore.lance.tableUri to an s3:// URI or a local folder" -}}
  {{- end -}}
  {{- if .Values.qdrant.networkMode.deploySubchart -}}
    {{- fail "vectorStore.backend is lance, but qdrant.networkMode.deploySubchart would still deploy Qdrant: set it to false" -}}
  {{- end -}}
  {{- $wi := $l.s3.webIdentity -}}
  {{- if ne (empty $wi.roleArn) (empty $wi.tokenFile) -}}
    {{- fail "vectorStore.lance.s3.webIdentity needs both roleArn and tokenFile" -}}
  {{- end -}}
  {{- if and $wi.stsEndpoint (not $wi.tokenFile) -}}
    {{- fail "vectorStore.lance.s3.webIdentity.stsEndpoint needs roleArn and tokenFile" -}}
  {{- end -}}
  {{- if and $wi.tokenFile $l.s3.existingSecret -}}
    {{- fail "vectorStore.lance.s3: set existingSecret or webIdentity, not both" -}}
  {{- end -}}
  {{- $tuning := include "nextcloud-mcp-server.lanceTuning" . | fromJson -}}
  {{- $reserved := list "LANCE_TABLE_URI" "LANCE_COMMIT" "LANCE_VERSION_STORE_DSN" "LANCE_ENDPOINT" "LANCE_REGION" "LANCE_PATH_STYLE" "LANCE_S3_UNSIGNED_PAYLOAD" "LANCE_ACCESS_KEY_ID" "LANCE_SECRET_ACCESS_KEY" -}}
  {{- range $name, $_ := $l.settings -}}
    {{- if or (not (hasPrefix "LANCE_" $name)) (has $name $reserved) -}}
      {{- fail (printf "vectorStore.lance.settings.%s is not allowed: use it only for LANCE_* settings, and set the table, commit and s3 values under vectorStore.lance" $name) -}}
    {{- end -}}
    {{- if hasKey $tuning $name -}}
      {{- fail (printf "vectorStore.lance.settings.%s is also set by its named value under vectorStore.lance: remove one of the two" $name) -}}
    {{- end -}}
  {{- end -}}
  {{- if and $l.maintenanceJob.enabled (not .Values.database.url) (not .Values.database.existingSecret) -}}
    {{- fail "vectorStore.lance.maintenanceJob needs the same database as the server: set database.url or database.existingSecret" -}}
  {{- end -}}
  {{- if and $l.maintenanceJob.enabled (hasKey $l.settings "LANCE_MAINTENANCE_INTERVAL") -}}
    {{- fail "vectorStore.lance.settings.LANCE_MAINTENANCE_INTERVAL has no effect with maintenanceJob.enabled, which turns the schedule in the server off: remove one of the two" -}}
  {{- end -}}
  {{- $path := include "nextcloud-mcp-server.lanceLocalPath" . -}}
  {{- if and $path (hasPrefix "/app/data/" (printf "%s/" $path)) -}}
    {{- if or .Values.ingest.splitWorker .Values.autoscaling.enabled $l.maintenanceJob.enabled (gt (int .Values.replicaCount) 1) -}}
      {{- fail "vectorStore.lance.tableUri is a folder on the data volume, which only one pod can use: with ingest.splitWorker, autoscaling, maintenanceJob or more than one replica, use an s3:// URI" -}}
    {{- end -}}
  {{- else if $path -}}
    {{- $covered := false -}}
    {{- range .Values.volumeMounts -}}
      {{- if hasPrefix (printf "%s/" (trimSuffix "/" .mountPath)) (printf "%s/" $path) -}}
        {{- $covered = true -}}
      {{- end -}}
    {{- end -}}
    {{- if not $covered -}}
      {{- fail (printf "vectorStore.lance.tableUri is the local folder %s, but no volumeMount covers it: use a folder under /app/data, or add a persistent volume with .Values.volumes and .Values.volumeMounts" $path) -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- end }}

{{/*
A setting as text. Numbers from a values file are floats: without int64,
1073741824 would render as 1.073741824e+09.
*/}}
{{- define "nextcloud-mcp-server.lanceValue" -}}
{{- if kindIs "float64" . }}{{ printf "%d" (int64 .) }}{{ else }}{{ toString . }}{{ end -}}
{{- end }}

{{/*
The named Lance tuning values that are set, as JSON {"LANCE_…": "value"}. This
table is the only place that maps them to their variables.
*/}}
{{- define "nextcloud-mcp-server.lanceTuning" -}}
{{- $names := dict
  "search" (dict
    "indexCacheSizeBytes" "LANCE_INDEX_CACHE_SIZE_BYTES"
    "metadataCacheSizeBytes" "LANCE_METADATA_CACHE_SIZE_BYTES"
    "nprobes" "LANCE_NPROBES"
    "candidates" "LANCE_SEARCH_CANDIDATES"
    "exactScanMaxRows" "LANCE_EXACT_SCAN_MAX_ROWS"
    "preloadTimeoutSeconds" "LANCE_PRELOAD_TIMEOUT_SECONDS"
    "indexWatchSeconds" "LANCE_INDEX_WATCH_SECONDS")
  "write" (dict
    "maxWait" "LANCE_WRITE_MAX_WAIT"
    "minRows" "LANCE_WRITE_MIN_ROWS"
    "batchMaxRows" "LANCE_WRITE_BATCH_MAX_ROWS"
    "queueMaxRows" "LANCE_WRITE_QUEUE_MAX_ROWS")
  "upkeep" (dict
    "minInterval" "LANCE_UPKEEP_MIN_INTERVAL"
    "smallFragments" "LANCE_UPKEEP_SMALL_FRAGMENTS"
    "unindexedRows" "LANCE_UPKEEP_UNINDEXED_ROWS"
    "keyIndexUnindexedRows" "LANCE_KEY_INDEX_UNINDEXED_ROWS"
    "vectorBuildMaxRows" "LANCE_UPKEEP_VECTOR_BUILD_MAX_ROWS")
  "vectorIndex" (dict
    "type" "LANCE_VECTOR_INDEX_TYPE"
    "partitions" "LANCE_VECTOR_INDEX_PARTITIONS"
    "numBits" "LANCE_VECTOR_INDEX_NUM_BITS"
    "sampleRate" "LANCE_VECTOR_INDEX_SAMPLE_RATE"
    "buildMaxRows" "LANCE_INDEX_BUILD_MAX_ROWS") -}}
{{- $lance := .Values.vectorStore.lance -}}
{{- $env := dict -}}
{{- range $group, $vars := $names -}}
  {{- range $key, $value := index $lance $group -}}
    {{- if not (hasKey $vars $key) -}}
      {{- fail (printf "vectorStore.lance.%s.%s is not a known value; other LANCE_* settings go in vectorStore.lance.settings" $group $key) -}}
    {{- end -}}
    {{- /* 0 is a value; only empty and null mean "server default" */ -}}
    {{- if not (or (kindIs "invalid" $value) (eq (toString $value) "")) -}}
      {{- $_ := set $env (get $vars $key) (include "nextcloud-mcp-server.lanceValue" $value) -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- toJson $env -}}
{{- end }}

{{/*
Lance settings for the API pod, the workers and the maintenance job.
*/}}
{{- define "nextcloud-mcp-server.lanceEnv" -}}
{{- $l := .Values.vectorStore.lance -}}
- name: VECTOR_BACKEND
  value: "lance"
- name: LANCE_TABLE_URI
  value: {{ $l.tableUri | quote }}
{{- with $l.commit }}
- name: LANCE_COMMIT
  value: {{ . | quote }}
{{- end }}
{{- with $l.versionStore.existingSecret }}
- name: LANCE_VERSION_STORE_DSN
  valueFrom:
    secretKeyRef:
      name: {{ . | quote }}
      key: {{ $l.versionStore.secretKey | quote }}
{{- end }}
{{- with $l.s3.endpoint }}
- name: LANCE_ENDPOINT
  value: {{ . | quote }}
{{- end }}
{{- with $l.s3.region }}
- name: LANCE_REGION
  value: {{ . | quote }}
{{- end }}
{{- if $l.s3.pathStyle }}
- name: LANCE_PATH_STYLE
  value: "true"
{{- end }}
{{- if $l.s3.unsignedPayload }}
- name: LANCE_S3_UNSIGNED_PAYLOAD
  value: "true"
{{- end }}
{{- with $l.s3.existingSecret }}
- name: LANCE_ACCESS_KEY_ID
  valueFrom:
    secretKeyRef:
      name: {{ . | quote }}
      key: {{ $l.s3.accessKeyIdKey | quote }}
- name: LANCE_SECRET_ACCESS_KEY
  valueFrom:
    secretKeyRef:
      name: {{ . | quote }}
      key: {{ $l.s3.secretAccessKeyKey | quote }}
{{- end }}
{{- with $l.s3.webIdentity }}
{{- if .tokenFile }}
- name: AWS_ROLE_ARN
  value: {{ .roleArn | quote }}
- name: AWS_WEB_IDENTITY_TOKEN_FILE
  value: {{ .tokenFile | quote }}
# The token is the login, so skip the AWS SDK's instance metadata lookup:
# where that address is blocked, every table open waits about 1 s for it.
- name: AWS_EC2_METADATA_DISABLED
  value: "true"
{{- end }}
{{- with .stsEndpoint }}
- name: AWS_ENDPOINT_URL_STS
  value: {{ . | quote }}
{{- end }}
{{- end }}
{{- if $l.maintenanceJob.enabled }}
# The CronJob maintains the table, not the server
- name: LANCE_MAINTENANCE_INTERVAL
  value: "0"
{{- end }}
{{- range $name, $value := include "nextcloud-mcp-server.lanceTuning" . | fromJson }}
- name: {{ $name }}
  value: {{ $value | quote }}
{{- end }}
{{- range $name, $value := $l.settings }}
{{- if not (kindIs "invalid" $value) }}
- name: {{ $name }}
  value: {{ include "nextcloud-mcp-server.lanceValue" $value | quote }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Minimum server release that understands INGEST_PREPARE_SLOTS (Deck #2892,
nextcloud-mcp-server #2328). Older servers ignore the variable silently, so the
Lance worker defaults only apply from this version on. Change it here only.
*/}}
{{- define "nextcloud-mcp-server.prepareSlotsMinVersion" -}}
0.308.0
{{- end }}

{{/*
"true" when the server image is at or above prepareSlotsMinVersion, else "".
Only the release core of the tag counts: a leading `v` is stripped and anything
after `<major>.<minor>.<patch>` (a `-…` or `+…` suffix) is ignored, because
semver reads such a suffix as a pre-release that fails `>=` constraints. A tag
with no release core (a digest or branch tag) counts as new.
*/}}
{{- define "nextcloud-mcp-server.supportsPrepareSlots" -}}
{{- $tag := include "nextcloud-mcp-server.imageTag" . | toString | trimPrefix "v" }}
{{- $core := regexFind "^[0-9]+\\.[0-9]+\\.[0-9]+" $tag }}
{{- if or (not $core) (semverCompare (printf ">=%s" (include "nextcloud-mcp-server.prepareSlotsMinVersion" .)) $core) -}}
true
{{- end }}
{{- end }}

{{/*
Effective ingest limits of one worker Deployment (Deck #2892). Takes
(dict "root" $ "tier" $tier) and returns JSON {"concurrency": "", "slots": ""};
an empty string means the chart renders nothing for it.

- concurrency: the tier's value, then ingest.worker.concurrency, then (Lance,
  server >= the minimum, untiered worker or `fast` tier only) 16.
- slots (INGEST_PREPARE_SLOTS): the tier's prepareSlots, then
  ingest.worker.prepareSlots, then the same Lance default min(4, jobs). Empty
  when INGEST_PREPARE_SLOTS is already in extraEnv / ingest.worker.extraEnv
  (the operator's entry wins, no duplicate env name).
Fails when an operator-set prepareSlots exceeds the worker's effective jobs
(the CLI concurrency, else semanticSearch.processorWorkers), or is set for a
server below the minimum version.
*/}}
{{- define "nextcloud-mcp-server.workerIngestLimits" -}}
{{- $root := .root }}
{{- $tier := .tier | default dict }}
{{- $w := $root.Values.ingest.worker }}
{{- $name := $tier.name | default "" }}
{{- $label := ternary "ingest worker" (printf "ingest worker tier %q" $name) (eq $name "") }}
{{- $concurrency := $tier.concurrency | default $w.concurrency | default "" | toString }}
{{- $opSlots := $tier.prepareSlots | default $w.prepareSlots | default "" | toString }}
{{- $supported := include "nextcloud-mcp-server.supportsPrepareSlots" $root }}
{{- $minVersion := include "nextcloud-mcp-server.prepareSlotsMinVersion" $root }}
{{- $lanceDefaults := and (eq (toString $root.Values.vectorStore.backend) "lance") $supported (has $name (list "" "fast")) }}
{{- if and (not $concurrency) $lanceDefaults }}{{- $concurrency = "16" }}{{- end }}
{{- $jobs := int (default $root.Values.semanticSearch.processorWorkers $concurrency) }}
{{- $slots := "" }}
{{- if $opSlots }}
  {{- if not $supported }}
    {{- fail (printf "%s: prepareSlots needs nextcloud-mcp-server %s or later (image tag %q); older servers ignore INGEST_PREPARE_SLOTS" $label $minVersion (include "nextcloud-mcp-server.imageTag" $root)) }}
  {{- end }}
  {{- if gt (int $opSlots) $jobs }}
    {{- fail (printf "%s: prepareSlots %s exceeds the worker's %d concurrent jobs; set prepareSlots <= concurrency" $label $opSlots $jobs) }}
  {{- end }}
  {{- $slots = $opSlots }}
{{- else if $lanceDefaults }}
  {{- $slots = toString (min 4 $jobs) }}
{{- end }}
{{- range (concat ($root.Values.extraEnv | default list) ($w.extraEnv | default list)) }}
  {{- if and (kindIs "map" .) (eq (toString .name) "INGEST_PREPARE_SLOTS") }}{{- $slots = "" }}{{- end }}
{{- end }}
{{- dict "concurrency" $concurrency "slots" $slots | toJson }}
{{- end }}
