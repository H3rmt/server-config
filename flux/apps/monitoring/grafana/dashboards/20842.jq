(.templating.list[] | select(.name == "namespace") | .current.value) = "kube-system"
