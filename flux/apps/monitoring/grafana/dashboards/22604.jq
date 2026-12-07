# Doesnt have a promtheus template input, add one
.templating.list |= ([
  {
    "current": {
      "selected": false,
      "text": "Prometheus",
      "value": "Prometheus"
    },
    "hide": 0,
    "includeAll": false,
    "multi": false,
    "name": "DS_PROMETHEUS",
    "label": "datasource",
    "options": [],
    "query": "prometheus",
    "refresh": 1,
    "regex": "",
    "skipUrlSync": false,
    "type": "datasource"
  }
] + .)
