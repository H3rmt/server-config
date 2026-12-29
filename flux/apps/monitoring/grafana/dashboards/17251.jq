walk(
  if type == "object" and .uid? == "${DS_PROMETHEUS}" then
    .uid = "victoria-metrics-prometheus"
  elif type == "object" and (.expr? | type) == "string" then
    .expr |= gsub("rate\\(wireguard_latest_handshake_seconds\\[\\$__rate_interval\\]\\)"; "last_over_time(wireguard_latest_handshake_delay_seconds[$__interval])")
  else . end
)
| del(.__inputs, .__elements)
| .templating.list |= map(select(.name != "query0"))
| def add_peer_label:
    reduce [
      ["10[.]41[.]0[.]1/32", "hetzner-1"],
      ["10[.]41[.]0[.]2/32", "ovh-1"],
      ["10[.]41[.]0[.]3/32", "racknerd-1"],
      ["10[.]41[.]0[.]4/32", "home-2"],
      ["10[.]41[.]0[.]5/32", "raspi-1"]
    ][] as $peer (
      .;
      "label_replace(\(.), \"peer\", \"\($peer[1])\", \"allowed_ips\", \"\($peer[0])\")"
    );
  .panels[].targets[] |= (
    .expr |= add_peer_label
    | .editorMode = "code"
    | .legendFormat = "{{instance}} -> {{peer}}"
  )
| .panels[] |= (
    if .title == "Latest Handshakes (Seconds)" then
      .options.showValue = "never"
      | .fieldConfig.defaults.color = {mode: "thresholds"}
      | .fieldConfig.defaults.thresholds.steps = [
          {color: "green", value: null},
          {color: "yellow", value: 200},
          {color: "orange", value: 600},
          {color: "red", value: 1800},
          {color: "dark-red", value: 3600},
          {color: "gray", value: 31536000}
        ]
    else . end
  )
