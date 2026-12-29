walk(
  if type == "object" and (.expr? | type) == "string" then
    .expr |= gsub(
      "(?<metric>tor_relay_[a-zA-Z0-9_:]+)(?<range>\\[[^]]+\\])?(?<next>[^a-zA-Z0-9_:]|$)";
      if .next == "{" then
        "\(.metric)\(.range // "")\(.next)"
      else
        "\(.metric){service=~\"$service\"}\(.range // "")\(.next)"
      end
    )
  elif type == "object" and .uid? == "${DS_GRAFANACLOUD-RAJIN4463-PROM}" then
    .uid = "${datasource}"
  else . end
)
| del(.__inputs, .__elements)
| .templating.list = [
    {
      "current": {},
      "hide": 0,
      "includeAll": false,
      "label": "Metrics source",
      "multi": false,
      "name": "datasource",
      "options": [],
      "query": "prometheus",
      "queryValue": "",
      "refresh": 1,
      "regex": "",
      "skipUrlSync": false,
      "type": "datasource"
    },
    {
      "allValue": ".*",
      "current": {
        "selected": true,
        "text": "All",
        "value": "$__all"
      },
      "datasource": {
        "type": "prometheus",
        "uid": "${datasource}"
      },
      "definition": "label_values(tor_relay_traffic_bytes, service)",
      "hide": 0,
      "includeAll": true,
      "label": "Relay",
      "multi": true,
      "name": "service",
      "options": [],
      "query": {
        "query": "label_values(tor_relay_traffic_bytes, service)",
        "refId": "StandardVariableQuery"
      },
      "refresh": 1,
      "regex": "",
      "skipUrlSync": false,
      "sort": 0,
      "type": "query"
    }
  ]
