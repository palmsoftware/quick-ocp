# Inputs and Outputs

Full reference for the `palmsoftware/quick-ocp` action. The values here are kept in sync with [`action.yml`](../action.yml).

## Inputs

| Input | Description | Required | Default |
|-------|-------------|----------|---------|
| `ocpPullSecret` | Pull secret for OpenShift Local | Yes | — |
| `desiredOCPVersion` | OpenShift version to deploy (`4.20` or later including `5.0`, or `latest`; `4.18` and `4.19` are deprecated aliases for `4.20`) | No | `latest` |
| `crcVersion` | Specific CRC version to use (overrides version detection and pinning) | No | — |
| `bundleCache` | Cache the CRC bundles for faster startup | No | `false` |
| `imageBundleCache` | Pre-seed the CRC bundle from the Quay image cache before setup, and fetch the CRC binary from it when the OpenShift mirror fails | No | `true` |
| `crcMemory` | Memory allocation in MB for OpenShift Local | No | `10752` |
| `crcCpu` | CPU allocation for OpenShift Local | No | `4` |
| `crcDiskSize` | Disk size in GB for OpenShift Local | No | `31` |
| `waitForOperatorsReady` | Wait for all operators to be ready | No | `false` |
| `installTLSComplianceOperator` | Install the latest TLS Compliance Operator release | No | `false` |
| `installImageCertInfoOperator` | Install the latest Image Cert Info Operator release | No | `false` |
| `operatorTimeout` | Timeout in seconds for waiting for operators to become ready | No | `600` |
| `enableClusterMonitoring` | Enable the cluster monitoring stack (auto-increases memory to 14GiB) | No | `false` |
| `enableTelemetry` | Enable telemetry for OpenShift Local | No | `true` |
| `disableConnectivityCheck` | Disable the connectivity check for OpenShift Mirror | No | `false` |
| `disableResourcePrecheck` | Disable the resource precheck (CPU, memory, disk capacity validation) | No | `false` |
| `httpProxy` | HTTP proxy URL for CRC (e.g., `http://proxy.example.com:8080`) | No | — |
| `httpsProxy` | HTTPS proxy URL for CRC (e.g., `http://proxy.example.com:8080`) | No | — |
| `noProxy` | Comma-separated list of hosts/domains to exclude from proxying | No | — |
| `proxyCaFile` | Path to a CA certificate file for the proxy | No | — |
| `preloadImages` | Newline-separated list of container images to preload into the cluster registry | No | — |

Boolean inputs (`bundleCache`, `imageBundleCache`, `waitForOperatorsReady`, `installTLSComplianceOperator`, `installImageCertInfoOperator`, `enableTelemetry`, `disableConnectivityCheck`, `disableResourcePrecheck`, and `enableClusterMonitoring`) accept exactly lowercase `true` or `false`. Other values, including an explicitly empty value, fail before setup begins.

When either operator input is enabled, Quick OCP applies that operator's `install.yaml` from the upstream repository's latest GitHub release after cluster credentials are available. Applying the manifests does not wait for the operator deployments to become ready; set `waitForOperatorsReady: true` if you want Quick OCP to wait for operators after installation.

## Outputs

| Output | Description |
|--------|-------------|
| `ocp-version` | The deployed OpenShift version (e.g., `4.20.0`) |
| `crc-version` | The CRC version used (e.g., `2.66.0`) |
| `api-url` | The OpenShift API server URL (`https://api.crc.testing:6443`) |
| `console-url` | The OpenShift web console URL |
| `kubeadmin-password` | The kubeadmin password for cluster authentication (masked in logs) |
| `kubeconfig-path` | The path to the kubeconfig file for cluster access |
| `cache-hit` | Whether the CRC bundle cache was hit (`true`, `false`, or `disabled`) |
| `bundle-preseed-result` | Result of the Quay image cache pre-seed (`preseeded`, `skipped-existing`, `skipped-stale`, `skipped-unavailable`, `failed`; empty when disabled or not attempted) |
| `setup-duration` | Total deployment time in seconds |
| `download-duration` | Time to download/install CRC binary and restore bundle cache (seconds) |
| `crc-setup-duration` | Time for CRC setup and cluster start (seconds) |
| `node-ready-duration` | Time for cluster node to reach Ready state (seconds) |
| `operators-duration` | Time for cluster operators to become available (seconds; empty if `waitForOperatorsReady` is `false`) |
