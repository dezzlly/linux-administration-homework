{{- define "django.fullname" -}}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 50 | trimSuffix "-" -}}
{{- end -}}
{{- define "django.selector" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/component: web
{{- end -}}
{{- define "django.image" -}}
{{ required "Set image.repository to your ECR repository URL" .Values.image.repository }}:{{ required "Set image.tag to the pushed immutable image tag" .Values.image.tag }}
{{- end -}}
