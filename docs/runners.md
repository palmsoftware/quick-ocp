# Runner Requirements

## Supported Runners

This action is tested on the following GitHub Actions runners:

- `ubuntu-26.04` (OCP `4.22`, `5.0`, and `latest` only — older OCP versions fail SSH during CRC start; GitHub-hosted runners temporarily use the libvirt security workaround for split OVMF packages, then restore their original configuration)
- `ubuntu-24.04`
- `ubuntu-22.04`

> **`ubuntu-latest` is a moving target.** GitHub moved the label from `ubuntu-24.04` to `ubuntu-26.04` on 2026-11-16. Workflows that need OCP older than `4.22` should pin `runs-on: ubuntu-24.04` explicitly instead of tracking `ubuntu-latest`, or use `desiredOCPVersion: 4.22` or later.

## Known Limitations

- `ubuntu-20.04` is not supported due to the version of `libvirt` available in the mirrors not meeting the minimum version required by OpenShift Local.
- On self-hosted Ubuntu `26.04`, the action fails before changing libvirt security settings. The workaround changes host-wide libvirt configuration, so self-hosted users must configure OVMF/AppArmor compatibility themselves after reviewing their host security policy.

## Connectivity Requirements

This action requires network access to the **OpenShift Mirror** (`https://mirror.openshift.com`) for downloading CRC binaries and OpenShift client tools.

The action includes an automatic connectivity check that runs at the beginning of each workflow. It verifies reachability of the OpenShift Mirror (required) and the GitHub API (optional, non-fatal). Each check retries 5 times with exponential backoff (5s, 10s, 20s, 40s) to ride out brief outages. A `403`, `408`, `429` or `5xx` response, or a connection error, is treated as transient and retried; other `4xx` responses fail immediately. Retried attempts appear as `::warning::` annotations so a recovered retry is visible in the run summary. If the OpenShift Mirror is still unreachable, the action fails with the HTTP status or curl error from the last attempt.

With `imageBundleCache: true` (the default) an unreachable mirror is only a warning, because the [image cache](./caching.md) can supply the CRC binary and bundle.

You can disable this check by setting `disableConnectivityCheck: true` in your workflow:

```yaml
with:
  disableConnectivityCheck: true
```

Note: Disabling this check is not recommended as it may result in less clear error messages if connectivity issues occur during the workflow.

## Cluster Monitoring Resources

Setting `enableClusterMonitoring: true` deploys the OpenShift cluster monitoring stack (Prometheus, Alertmanager, etc.) inside the CRC VM. This has significant resource implications on free-tier runners:

- **Memory**: The action automatically increases CRC memory to 14,336 MB (14 GiB) if the configured value is lower. Free-tier runners have ~7 GB of host RAM, so the VM will rely heavily on swap.
- **Disk**: The monitoring stack pulls additional container images and generates metric data. Expect roughly 3-5 GB of extra disk usage on top of the base cluster.
- **Startup time**: Allow up to 60 minutes total — the monitoring pods (Prometheus, Alertmanager, node-exporter) may take several minutes to schedule and reach Ready state after the cluster is up.

```yaml
- uses: palmsoftware/quick-ocp@v1
  with:
    ocpPullSecret: $OCP_PULL_SECRET
    bundleCache: true
    enableClusterMonitoring: true
    crcMemory: '14336'
  env:
    OCP_PULL_SECRET: ${{ secrets.OCP_PULL_SECRET }}
```

**Recommendations:**

- Always use `bundleCache: true` to avoid adding bundle download time to an already long job.
- Set `timeout-minutes: 60` on the job to allow enough time for the monitoring stack to start.
- If you only need to verify monitoring is available and don't need it running for your tests, consider checking for the operator status rather than waiting for all pods.
