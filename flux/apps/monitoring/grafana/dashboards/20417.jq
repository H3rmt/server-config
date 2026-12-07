# Grafana.com revision 4 predates the Barman Cloud plugin metrics.
walk(
  if type == "object" and (.expr? | type) == "string" then
    .expr |= (
      gsub("cnpg_collector_last_available_backup_timestamp"; "barman_cloud_cloudnative_pg_io_last_available_backup_timestamp") |
      gsub("cnpg_collector_first_recoverability_point"; "barman_cloud_cloudnative_pg_io_first_recoverability_point") |
      gsub("cloudnative-pg-operator[.]\\+\\|cnpg-controller-manager[.]\\+"; "cloudnative-pg-operator.+|cnpg-controller-manager.+|postgres-operator-cloudnative-pg.+")
    )
  else . end
)
