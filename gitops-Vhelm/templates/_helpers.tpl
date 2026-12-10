{{/*
Expand the name of the chart.
*/}}
{{- define "vprofile.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "vprofile.fullname" -}}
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
{{- define "vprofile.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels shared across all resources.
*/}}
{{- define "vprofile.labels" -}}
helm.sh/chart: {{ include "vprofile.chart" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: {{ include "vprofile.name" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
{{- end }}

{{/*
Component-specific labels: expects dict "root" . "component" "database" "app" "vprodb" "tier" "database"
*/}}
{{- define "vprofile.componentLabels" -}}
{{ include "vprofile.labels" .root }}
app: {{ .app }}
tier: {{ .tier }}
app.kubernetes.io/name: {{ .app }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .component }}
{{- end }}

{{/*
Component selector labels: expects dict "root" . "app" "vprodb"
*/}}
{{- define "vprofile.selectorLabels" -}}
app: {{ .app }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
{{- end }}

{{/*
ServiceAccount name to use.
*/}}
{{- define "vprofile.serviceAccountName" -}}
{{- include "vprofile.fullname" . }}
{{- end }}

{{/*
Secret name containing DB and RabbitMQ credentials.
*/}}
{{- define "vprofile.secretName" -}}
{{- if .Values.secrets.existingSecret }}
{{- .Values.secrets.existingSecret }}
{{- else }}
{{- default (printf "%s-secrets" (include "vprofile.fullname" .)) .Values.secrets.nameOverride }}
{{- end }}
{{- end }}

{{/*
Docker registry pull secret name and .dockerconfigjson payload.
*/}}
{{- define "vprofile.dockerRegistrySecretName" -}}
{{- default (printf "%s-dockerregistry" (include "vprofile.fullname" .)) .Values.dockerregistry.secretName | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "vprofile.dockerConfigJson" -}}
{{- $server := required "dockerregistry.server is required when dockerregistry.enabled is true" .Values.dockerregistry.server -}}
{{- $username := required "dockerregistry.username is required when dockerregistry.enabled is true" .Values.dockerregistry.username -}}
{{- $password := required "dockerregistry.password is required when dockerregistry.enabled is true" .Values.dockerregistry.password -}}
{{- $email := .Values.dockerregistry.email | default "" -}}
{{- $auth := printf "%s:%s" $username $password | b64enc -}}
{{- $entry := dict "username" $username "password" $password "email" $email "auth" $auth -}}
{{- $auths := dict $server $entry -}}
{{- dict "auths" $auths | toJson | b64enc -}}
{{- end }}

{{/*
Component resource/service names (defaulting to vprofile app hostnames unless overridden).
*/}}
{{- define "vprofile.db.name" -}}
{{- default (printf "%s-db" (include "vprofile.fullname" .)) .Values.db.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "vprofile.db.pvcName" -}}
{{- if .Values.db.existingClaim }}
{{- .Values.db.existingClaim }}
{{- else }}
{{- printf "%s-pvc" (include "vprofile.db.name" .) | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}

{{- define "vprofile.memcached.name" -}}
{{- default (printf "%s-memcached" (include "vprofile.fullname" .)) .Values.memcached.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "vprofile.rabbitmq.name" -}}
{{- default (printf "%s-rabbitmq" (include "vprofile.fullname" .)) .Values.rabbitmq.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "vprofile.app.name" -}}
{{- default (printf "%s-app" (include "vprofile.fullname" .)) .Values.app.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "vprofile.app.serviceName" -}}
{{- default (include "vprofile.app.name" .) .Values.app.serviceNameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}
