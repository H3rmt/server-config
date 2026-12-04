# Kubernetes PVC and database recovery

This runbook covers restoring application PVCs, including Longhorn-backed filesystems and CloudNativePG databases backed up to OVH Object Storage. It is written for this repository's namespaces and services.

Related documentation:

- [PostgreSQL backup configuration](POSTGRES-BACKUPS.md)
- [Flux Kustomization pruning](https://fluxcd.io/flux/components/kustomize/kustomizations/#prune)
- [CloudNativePG 1.30 recovery](https://cloudnative-pg.io/docs/1.30/recovery/)
- [Barman Cloud Plugin 0.16 usage](https://cloudnative-pg.io/plugin-barman-cloud/docs/usage/)
- [Longhorn 1.13 restore from backup](https://longhorn.io/docs/1.13.0/snapshots-and-backups/backup-and-restore/restore-from-a-backup/)
- [Kubernetes PV reclaim policies](https://kubernetes.io/docs/concepts/storage/persistent-volumes/#reclaiming)

## Important: avoid pruning during a Flux ownership change

Before changing ownership:

1. Commit and reconcile `suspend: true` for the root/app Kustomizations, or
   suspend them from the CLI and immediately make the suspend declarative.
2. Add `kustomize.toolkit.fluxcd.io/prune: disabled` to persistent PVCs and
   their namespaces. For operator-managed data, also protect the owning
   operator resource (for example, the CNPG `Cluster` or Grafana `HelmRelease`).
3. Set PV reclaim policies to `Retain` before removing an owner. This preserves
   the volume data even if a PVC object is deleted by something other than Flux.
4. Establish and verify the new owner before removing the old inventory.

A live-only `kubectl patch ... suspend=true` can be reverted by GitOps. Keep the suspend state in the tracked manifests until it is safe to resume. 

## 1. Stop writes and suspend reconciliation

Suspend the root and application Kustomizations before scaling workloads down.
For this cluster, application Kustomizations are `echo`, `home-assistant`,
`monitoring`, `open-webui`, `pocket-id`, `renovate`, and `ai`:

```sh
kubectl patch kustomization flux-system -n flux-system --type=merge -p '{"spec":{"suspend":true}}'

for app in echo home-assistant monitoring open-webui pocket-id renovate ai; do
  kubectl patch kustomization "$app" -n flux-system --type=merge -p '{"spec":{"suspend":true}}'
done
```

Make these suspensions declarative in `flux/apps.yaml` before resuming the root Kustomization. Leave infrastructure controllers, Longhorn, the CNPG operator and the Barman Cloud plugin running.

Scale application Deployments down, but do not indiscriminately scale down operators. Hibernate CNPG clusters so PostgreSQL shuts down cleanly:

```sh
for ns in echo home-assistant monitoring open-webui pocket-id renovate ai; do
  for deployment in $(kubectl get deployments -n "$ns" -o name 2>/dev/null); do
    kubectl scale "$deployment" -n "$ns" --replicas=0
  done
done

kubectl annotate clusters.postgresql.cnpg.io storage -n home-assistant cnpg.io/hibernation=on --overwrite
kubectl annotate clusters.postgresql.cnpg.io storage -n pocket-id cnpg.io/hibernation=on --overwrite
```

Check `kubectl get deployments,statefulsets -A` and `kubectl get pods -A` before copying. A CNPG hibernation is complete when its Cluster reports `cnpg.io/hibernation=Hibernated` and the database pods are gone.

## 2. Inventory claims, PVs, and backups

Record the current claim-to-volume mapping before making changes:

```sh
kubectl get pvc -A -o wide
kubectl get pv -o custom-columns='PV:.metadata.name,CLAIM:.spec.claimRef.namespace/.spec.claimRef.name,STATUS:.status.phase,RECLAIM:.spec.persistentVolumeReclaimPolicy,CLASS:.spec.storageClassName'
```

For Longhorn, list completed backups and identify each backup's original PVC from its `KubernetesStatus` label. Prefer the latest completed backup from before the incident. Keep the backup URL, source volume name, size (bytes), backup timestamp, and original StorageClass together.

```sh
kubectl get backups.longhorn.io -n longhorn-system -o json |
  jq -r '.items[] | select(.status.state == "Completed") |
    [.metadata.name, .status.volumeName, .status.volumeSize,
     .status.lastSyncedAt, .status.url,
     .status.labels.KubernetesStatus] | @tsv'
```

For PostgreSQL, use the relevant `ObjectStore`, `Backup`, and WAL archive. This repository configures a 30-day Barman Cloud recovery window; see [`POSTGRES-BACKUPS.md`](POSTGRES-BACKUPS.md).

## 3. Restore Longhorn volumes to isolated PVCs

Do not restore directly over the only remaining copy. Create a Longhorn Volume from the backup under a new name, then bind it to a PV/PVC in a recovery namespace. Use the exact backup URL and volume size from the completed Backup resource.
Example:

```yaml
apiVersion: longhorn.io/v1beta2
kind: Volume
metadata:
  name: recovery-example
  namespace: longhorn-system
spec:
  size: "<BACKUP_VOLUME_SIZE_BYTES>"
  fromBackup: "<BACKUP_STATUS_URL>"
  numberOfReplicas: 1
  frontend: blockdev
---
apiVersion: v1
kind: PersistentVolume
metadata:
  name: recovery-example-pv
spec:
  capacity:
    storage: 4Gi # match the original claim
  volumeMode: Filesystem
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: longhorn
  csi:
    driver: driver.longhorn.io
    fsType: ext4
    volumeHandle: recovery-example
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: recovery-example
  namespace: recovery
  annotations:
    kustomize.toolkit.fluxcd.io/prune: disabled
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 4Gi
  storageClassName: longhorn
  volumeName: recovery-example-pv
```

Check the Longhorn Volume's `Restore` condition and `restoreRequired` field. Do not copy until `restoreRequired` is false and the restored PVC is `Bound`.

## 4. Restore CloudNativePG from Barman Cloud

Recovery is a bootstrap of a **new Cluster**, not an in-place restore. Start with one instance in an isolated Cluster in the source namespace. The following is a template; use the namespace's existing `postgres-backup` ObjectStore and secret:

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: storage-recovery
  namespace: home-assistant # or pocket-id
spec:
  instances: 1
  # must match exactly
  imageName: ghcr.io/cloudnative-pg/postgresql:18.7-system-trixie
  storage:
    storageClass: local-path
    size: 15Gi # 5Gi for pocket-id
  bootstrap:
    recovery:
      source: original
      database: app
      owner: app
      recoveryTarget:
        targetTime: "<SAFE_RFC3339_TIME>Z"
  externalClusters:
    - name: original
      plugin:
        name: barman-cloud.cloudnative-pg.io
        parameters:
          barmanObjectName: postgres-backup
          serverName: storage
```

To inspect a recovery:

```sh
kubectl get cluster storage-recovery -n NAMESPACE -o yaml
kubectl get jobs,pods,pvc -n NAMESPACE
kubectl logs job/storage-recovery-1-full-recovery -n NAMESPACE --all-containers
kubectl exec -n NAMESPACE storage-recovery-1 -- \
  psql -U postgres -d app -Atc \
  "select pg_is_in_recovery(); select count(*) from information_schema.tables where table_schema not in ('pg_catalog','information_schema');"
```

`recovery ended before configured recovery target was reached` means WAL did
not reach `targetTime`; the subsequent missing-socket message is usually a
consequence of PostgreSQL shutting down. Compare the configured target with the
last archived/last completed transaction time in the PostgreSQL logs, then
recreate the temporary recovery Cluster with an earlier target.

If no point-in-time target is needed, omitting `recoveryTarget` lets CNPG recover
to the end of the available WAL. Only do this when the archive cannot include a
newer/empty timeline from a replacement cluster. When the source and destination
share an ObjectStore, use a unique `serverName` for the destination's WAL
archiving plugin to avoid mixing the new timeline with the source archive.

After the isolated restore is healthy and its data is verified, recreate the
production Cluster using the normal service name (here, `storage`) and the
chosen recovery target. That preserves app connection names such as
`storage-rw`. Keep the isolated Cluster until the production Cluster is Ready
and verified; then remove only the temporary Cluster/PVCs deliberately.

## 5. Copy filesystem PVCs

PVCs are namespace-scoped; a single Pod cannot mount claims from both `recovery` and the app namespace. Run a helper Pod in each namespace, mounting the source claim read-only and the destination claim writable. Stop all app writers first.

For small-to-medium data, stage with `kubectl cp` into `/tmp`, then copy to the destination helper Pod:

```sh
kubectl cp -n recovery SOURCE_POD:/data/. /tmp/pvc-recovery/
kubectl cp /tmp/pvc-recovery/. -n APP_NAMESPACE DESTINATION_POD:/data/
```

the copy overwrites matching paths and leaves unrelated files alone. `kubectl cp` may time out on large transfers and skips symlinks.
For large data, use an in-cluster direct Pod-to-Pod tar stream over a temporary internal port.
For example, stream a tar from the read-only source helper to the destination helper with `nc`, extracting into the destination mount.

Verify file counts, sizes, and important files before restarting the app. Do not copy PostgreSQL `PGDATA` with `kubectl cp`; restore PostgreSQL through CNPG/Barman.
