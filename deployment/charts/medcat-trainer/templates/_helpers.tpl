{{/*
Expand the name of the chart.
*/}}
{{- define "medcat-trainer-helm.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "medcat-trainer-helm.fullname" -}}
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

{{/* Name the client Service using the short Trainer name. */}}
{{- define "medcat-trainer-helm.serviceName" -}}
{{- $name := default "medcat-trainer" .Values.nameOverride -}}
{{- $releaseName := .Release.Name -}}
{{- if not (contains $name $releaseName) -}}
{{- $releaseName = printf "%s-%s" $releaseName $name -}}
{{- end -}}
{{- default $releaseName .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "medcat-trainer-helm.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "medcat-trainer-helm.labels" -}}
helm.sh/chart: {{ include "medcat-trainer-helm.chart" . }}
{{ include "medcat-trainer-helm.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: cogstack
{{- end }}

{{/*
Selector labels
*/}}
{{- define "medcat-trainer-helm.selectorLabels" -}}
app.kubernetes.io/name: {{ include "medcat-trainer-helm.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "medcat-trainer-helm.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "medcat-trainer-helm.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/* =========================================================================
   Dependencies
=========================================================================== */}}

{{- /*
Return Solr host: either user-supplied or constructed from release name
*/ -}}
{{- define "medcat-trainer-helm.solrHost" -}}
{{- .Values.solrHost | default (include "medcat-trainer-helm.solrName" .) -}}
{{- end -}}

{{- define "medcat-trainer-helm.solrName" -}}
{{- .Values.solr.fullnameOverride | default (printf "%s-solr" .Release.Name) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "medcat-trainer-helm.zookeeperName" -}}
{{- .Values.solr.zookeeper.fullnameOverride | default (printf "%s-zookeeper" .Release.Name) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "medcat-trainer-helm.postgresqlName" -}}
{{- .Values.postgresql.fullnameOverride | default (printf "%s-postgresql" .Release.Name) | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "medcat-trainer-helm.dependencySelector" -}}
app.kubernetes.io/name: {{ .name }}
app.kubernetes.io/instance: {{ .release }}
app.kubernetes.io/component: {{ .component }}
{{- end -}}

{{- define "medcat-trainer-helm.dependencyClaim" -}}
- metadata:
    name: data
  spec:
    accessModes:
      {{- toYaml (.accessModes | default (list "ReadWriteOnce")) | nindent 6 }}
    {{- if .storageClass }}
    storageClassName: {{ if eq .storageClass "-" }}""{{ else }}{{ .storageClass | quote }}{{ end }}
    {{- end }}
    resources:
      requests:
        storage: {{ .size | quote }}
{{- end }}

{{- /*
Return Solr port: either user-supplied or default from values
*/ -}}
{{- define "medcat-trainer-helm.solrPort" -}}
{{- if .Values.solrPort }}
{{- .Values.solrPort }}
{{- else }}
{{- .Values.solr.service.ports.http }}
{{- end }}
{{- end }}

{{/*
Validate tracing.otlp: when otlp.enabled is true, at least one of grpc.enabled or http.enabled must be true.
*/}}
{{- define "medcat-trainer-helm.validateTracing" -}}
{{- if and .Values.tracing .Values.tracing.otlp (eq .Values.tracing.otlp.enabled true) -}}
{{- if not (or (index .Values.tracing.otlp.grpc "enabled") (index .Values.tracing.otlp.http "enabled")) -}}
{{- fail "tracing.otlp.enabled is true but neither tracing.otlp.grpc.enabled nor tracing.otlp.http.enabled is true. Enable at least one of tracing.otlp.grpc.enabled or tracing.otlp.http.enabled." -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Convert tracing.resourceAttributes (object) to OTEL CSV format: key1=value1,key2=value2,...
Values in the map are templated (e.g. "{{ .Release.Name }}") so they are evaluated at render time.
*/}}
{{- define "medcat-trainer-helm.tracingResourceAttributesCsv" -}}
{{- $root := . -}}
{{- $parts := list -}}
{{- range $name, $value := .Values.tracing.resourceAttributes -}}
{{- $parts = append $parts (printf "%s=%s" $name (tpl (toString $value) $root)) -}}
{{- end -}}
{{- join "," $parts | quote -}}
{{- end -}}
