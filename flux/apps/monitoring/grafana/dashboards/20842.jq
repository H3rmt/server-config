(.templating.list[] | select(.name == "namespace") | .current.value) = "kube-system" |
  del(.panels[] | select(.title == "ACME Requests by Cluster")) |
  (.panels[] | .targets[] | select(.legendFormat == "{{cluster}} - {{exported_namespace}} - {{name}}") | .legendFormat) = "{{name}} - {{exported_namespace}}"
