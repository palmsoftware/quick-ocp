# quick-ocp

[![Nightly Test](https://github.com/palmsoftware/quick-ocp/actions/workflows/nightly.yml/badge.svg?branch=main)](https://github.com/palmsoftware/quick-ocp/actions/workflows/nightly.yml)
[![Test Changes](https://github.com/palmsoftware/quick-ocp/actions/workflows/pre-main.yml/badge.svg?branch=main)](https://github.com/palmsoftware/quick-ocp/actions/workflows/pre-main.yml)
[![Update Major Version Tag](https://github.com/palmsoftware/quick-ocp/actions/workflows/update-major-tag.yml/badge.svg?branch=main)](https://github.com/palmsoftware/quick-ocp/actions/workflows/update-major-tag.yml)

Quickly spawns an OCP cluster using [OpenShift Local](https://developers.redhat.com/products/openshift-local/overview) for use on GitHub Actions.

This will work on the free tier lowest resource runners at the moment with additional runner support added later if needed.

Read more about GitHub Actions runners [here](https://docs.github.com/en/actions/concepts/runners/github-hosted-runners).

If you are looking to quickly spawn Kubernetes in your Action runner, try [quick-k8s](https://github.com/palmsoftware/quick-k8s).

## Quick Start

You will need to supply your OCP Pull Secret as a GitHub Actions Secret. Your pull secret can be acquired from [here](https://console.redhat.com/openshift/install/pull-secret). Click on "Download Pull Secret" and copy the contents into your secret.

```yaml
steps:
  - name: Set up Quick-OCP
    uses: palmsoftware/quick-ocp@v1
    with:
      ocpPullSecret: $OCP_PULL_SECRET
    env:
      OCP_PULL_SECRET: ${{ secrets.OCP_PULL_SECRET }}
```

## Common Inputs

| Input | Description | Default |
|-------|-------------|---------|
| `ocpPullSecret` | Pull secret for OpenShift Local (required) | — |
| `desiredOCPVersion` | OpenShift version to deploy (`4.20` or later, or `latest`) | `latest` |
| `bundleCache` | Cache the CRC bundles for faster startup | `false` |
| `imageBundleCache` | Pre-seed the bundle from the Quay image cache on cache misses | `true` |
| `crcMemory` | Memory allocation in MB | `10752` |
| `crcCpu` | CPU allocation | `4` |
| `waitForOperatorsReady` | Wait for all operators to be ready | `false` |
| `enableClusterMonitoring` | Enable the cluster monitoring stack | `false` |

See the [full inputs and outputs reference](./docs/inputs.md) for every input, the boolean-input rules, and the action's outputs.

## Supported Runners

Tested on `ubuntu-22.04`, `ubuntu-24.04`, and `ubuntu-26.04`. On `ubuntu-26.04`, only OCP `4.22`, `5.0`, and `latest` are supported; pin `ubuntu-24.04` to test older versions. See [Runner Requirements](./docs/runners.md) for details and the `ubuntu-latest` caveat.

## Documentation

- [Inputs and Outputs](./docs/inputs.md)
- [OpenShift and CRC Version Selection](./docs/version-selection.md)
- [Bundle Caching and Image Preloading](./docs/caching.md)
- [Runner Requirements](./docs/runners.md)
- [Troubleshooting](./docs/troubleshooting.md)

## References

- [install-oc-tools.sh](./scripts/install-oc-tools.sh) was adapted from [install-oc-tools](https://github.com/cptmorgan-rh/install-oc-tools) with modifications for `aarch64`.
