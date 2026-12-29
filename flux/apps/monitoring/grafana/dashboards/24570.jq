walk(
  if type == "object" and .uid? == "${DS_GRAFANACLOUD-RAJIN4463-PROM}" then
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
    }
  ]
