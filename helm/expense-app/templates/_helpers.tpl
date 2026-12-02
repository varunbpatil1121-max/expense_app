{{/* Labels added to every object */}}
{{- define "expense-app.labels" -}}
app.kubernetes.io/part-of: expense-app
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/instance: {{ .Release.Name }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}

{{/* Name of the Secret holding the MongoDB root user */}}
{{- define "expense-app.mongoSecret" -}}
{{- .Values.mongo.existingSecret | default "mongo-credentials" -}}
{{- end }}

{{/* env entries for the MongoDB root user, read from the Secret */}}
{{- define "expense-app.mongoCredentialsEnv" -}}
- name: MONGO_ROOT_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ include "expense-app.mongoSecret" . }}
      key: MONGO_ROOT_USERNAME
- name: MONGO_ROOT_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "expense-app.mongoSecret" . }}
      key: MONGO_ROOT_PASSWORD
{{- end }}
