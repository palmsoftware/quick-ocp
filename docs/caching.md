# Bundle Caching and Image Preloading

## GitHub Actions Bundle Cache

Set `bundleCache: true` to cache the CRC bundles in the GitHub Actions cache. The cache holds the compressed bundle across runs, so later jobs skip the 3-5 GB download and extract the bundle directly.

The repository cache quota is 10 GB, which cannot hold every ~5.7 GB bundle, so entries are constantly evicted. Treat a cache miss as the normal case — see [Image Bundle Cache (Quay)](#image-bundle-cache-quay) for the fallback that avoids the mirror.

## Image Bundle Cache (Quay)

When the GitHub Actions bundle cache misses, the action pre-seeds the CRC bundle from a public Quay image cache ([`palmsoftware/quick-ocp-cache`](https://github.com/palmsoftware/quick-ocp-cache)) before running `crc setup`. This avoids downloading the bundle from the OpenShift mirror, which is the most fragile part of the deployment.

**How it works:**

- Runs whenever `imageBundleCache` is `true` (the default). It self-skips — no network — when the GitHub Actions bundle cache already provided a valid bundle, and still runs after a cache "hit" that yielded only corrupt bundles.
- Pulls `quay.io/bapalm/quick-ocp-cache:<ocp-minor>-<arch>` (for `desiredOCPVersion: latest`, the minor is derived from the z-version embedded in the resolved CRC binary — e.g. `latest` → 5.0.3 → the `5.0` image), extracts the bundle into `~/.crc/cache/`, and verifies it matches that exact z-version. `crc setup` then uses the pre-seeded bundle instead of downloading it.
- The `bundle-preseed-result` output reports the outcome: `preseeded`, `skipped-existing`, `skipped-stale`, `skipped-unavailable`, or `failed`.

**Failure is always non-fatal:** any pre-seed problem (missing image, stale content, extraction failure) logs a warning and falls back to the normal `crc setup` mirror download. A pre-seed bug cannot fail your job.

**Fallback after a setup failure:** if `crc setup` fails, including a stalled mirror download (see [CRC Setup Failures](./troubleshooting.md#crc-setup-failures)), the **Pull bundle from image cache (fallback)** step pulls the same Quay image and setup runs once more. This happens even when `imageBundleCache` is `false`, because setup has already failed at that point.

Limitations:

- When the resolved version has no matching Quay image yet (e.g. `desiredOCPVersion: latest` moves to a brand-new minor before the cache repo builds its image), the pre-seed skips gracefully and the mirror download remains the path.
- Image freshness depends on the `palmsoftware/quick-ocp-cache` repo's weekly rebuilds. This repository's CI verifies each pinned image's content against the CRC version pins on every PR and nightly, so a stale image surfaces at CI time rather than at runtime.

**CRC binary fallback:** the mirror answers HTTP 403 to some runner IPs for the length of a job. When `imageBundleCache` is `true`, a failed CRC binary download falls back to the copy inside the cache image, and only that layer (~40 MB) is downloaded. `oc` and `kubectl` fall back to the `oc` bundled with CRC. `crc setup` also looks up a signed bundle hash on the mirror; when that fails and a bundle is cached, the action passes it to CRC as a local file, which skips that signature check.

Set `imageBundleCache: false` to skip the pre-seed (e.g., for restricted-network runners without Quay access). This does not disable the fallback after a setup failure described above.

## Preloading Container Images

Use the `preloadImages` input to mirror container images into the cluster's internal registry before your tests run. This is useful when your tests deploy workloads that pull from external registries — preloading avoids pull failures and speeds up pod startup.

Images are specified as a newline-separated list using YAML's pipe (`|`) syntax:

```yaml
- uses: palmsoftware/quick-ocp@v1
  with:
    ocpPullSecret: $OCP_PULL_SECRET
    bundleCache: true
    preloadImages: |
      docker.io/library/nginx:latest
      quay.io/myorg/myapp:v1.2.3
  env:
    OCP_PULL_SECRET: ${{ secrets.OCP_PULL_SECRET }}
```

Each image is mirrored into the `openshift` namespace as an ImageStream. For example, `docker.io/library/nginx:latest` becomes available as `nginx:latest` in the `openshift` namespace:

```bash
oc get imagestream nginx -n openshift
```

Lines starting with `#` and blank lines are ignored, so you can comment your image list.
