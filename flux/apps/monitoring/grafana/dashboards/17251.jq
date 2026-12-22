walk(
  if type == "object" and .uid? == "${DS_PROMETHEUS}" then
    .uid = "victoria-metrics-prometheus"
  elif type == "object" and (.expr? | type) == "string" then
    .expr |= gsub("rate\\(wireguard_latest_handshake_seconds\\[\\$__rate_interval\\]\\)"; "wireguard_latest_handshake_delay_seconds")
  else . end
)
| del(.__inputs, .__elements)
| .templating.list |= map(select(.name != "query0"))
| .panels[].targets[] |= (
    if .legendFormat? == "{{allowed_ips}}" then
      .legendFormat = "{{instance}} - {{allowed_ips}}"
    else . end
  )
