# Troubleshooting

## OOM Kills

**Symptom:** The job fails with `crc start` errors, or the CRC VM becomes unresponsive. The runner's dmesg may show `Out of memory: Killed process`.

**Cause:** Free-tier runners have ~7 GB of RAM. The CRC VM is allocated 10,752 MB by default, so it relies on swap. Heavy workloads or enabling cluster monitoring (14 GiB) increases pressure further.

**Mitigations:**

- The action automatically creates swap on `/mnt` and protects CRC/QEMU processes from the OOM killer.
- Use `bundleCache: true` to avoid downloading the 3-5 GB bundle during the job, freeing memory during the critical startup window.
- Do not increase `crcMemory` above what your tests require. The default of 10,752 MB is CRC's minimum; lowering it is not supported.
- Avoid running memory-intensive steps before `crc start` completes.

## Disk Space Exhaustion

**Symptom:** The job fails during CRC setup, bundle extraction, or cluster startup with errors about insufficient disk space.

**Cause:** The CRC bundle is 3-5 GB compressed, and the extracted VM image plus cluster data can use 20+ GB. Free-tier runners have limited disk on the root partition.

**Mitigations:**

- The action uses [quick-cleanup](https://github.com/palmsoftware/quick-cleanup) in aggressive mode to free space before cluster creation and relocates Docker storage to the larger `/mnt` partition.
- Use `bundleCache: true` — cached bundles are stored via GitHub Actions cache and extracted directly, avoiding a separate download.
- The action prints a comprehensive disk space report at the end of each run. Look for the **Comprehensive Disk Space Report** step in the job output to see where space was consumed.

## CRC Start Failures

**Symptom:** The `Run setup` step fails after one or more retries with errors like `Failed to connect to the CRC VM with SSH`, `connection refused`, or `Failed to update pull secret`.

**Cause:** CRC start can fail transiently due to VM boot timing, SSH connectivity, or resource pressure. The action retries up to 3 times with a 10-second delay between attempts.

**What to check:**

- Expand the **CRC Setup and Start** group in the job log to see the full output from each attempt.
- If every attempt fails with the same error, it's likely a resource issue (see OOM and disk sections above).
- If the error mentions `kubeconfig` or `pull secret`, these are typically transient and resolve on retry.

## Missing kubeconfig contexts after CRC start

**Symptom:** `crc start` reports `Started the OpenShift cluster`, but its log also contains `level=error msg="Cannot update kubeconfig: ..."` (for example an `EOF` from `oauth-openshift.apps-crc.testing`), and `oc` commands fail.

**Cause:** CRC adds the `crc-admin` and `crc-developer` contexts to `~/.kube/config` by logging in through the cluster's OAuth route. If that route isn't ready yet, CRC logs the error and still exits successfully, leaving no working context.

**What the action does:** the **Ensure kubeconfig contexts** step checks `crc-admin`. If it's missing or rejected, the step recreates both contexts with the same OAuth logins, trusting the API server CA from `~/.crc/machines/crc/kubeconfig` and the ingress router CA, and retries for up to 10 minutes while the OAuth route settles. If the route never becomes ready, the step fails and prints node and `authentication`/`ingress` operator state from CRC's admin kubeconfig.

## CRC Setup Failures

**Symptom:** The `Run setup` step fails after retries with bundle download or uncompression errors, or logs `crc setup made no progress for 300s` after a `Downloading bundle` line.

**Cause:** `crc setup` downloads and uncompresses the ~5.7 GB CRC bundle; both stages can fail transiently. The action handles two failure modes:

- **Errors:** setup is retried up to 3 times, removing partial (under 1 GiB) bundles and stale extraction directories between attempts.
- **Stalls:** a hung download never exits on its own. A watchdog kills `crc setup` once `~/.crc/cache` has not grown for 300 seconds, removes the partial bundle, and fails without retrying the mirror.

Either way, the final failure prints the last attempt's log, cache contents, disk usage, and a libvirt journal tail. The **Pull bundle from image cache (fallback)** step then pulls the bundle from Quay, and **Retry setup after bundle recovery** runs setup again.

**What to check:**

- Expand the **CRC Setup and Start** group in the job log — each attempt writes `/tmp/crc-setup-attempt-<n>.log` and the final failure dumps the last 80 lines.
- If the fallback step also fails, the Quay image for that OCP version is missing or stale and the mirror is the only source left.
- Check the `Bundle Pre-seed` row in the job summary: `skipped-stale` or `skipped-unavailable` means the Quay image cache could not supply the bundle and the mirror download was used.
- Repeated identical failures across attempts usually indicate a mirror outage or disk pressure (see [Disk Space Exhaustion](#disk-space-exhaustion) above).

## Operator Timeout

**Symptom:** The job succeeds at creating the cluster but fails at the `Wait for operators to be available` step.

**Cause:** Some operators take longer to roll out on resource-constrained runners. The default timeout is 600 seconds (10 minutes).

**Mitigations:**

- Increase the timeout: `operatorTimeout: '900'`
- If you don't need all operators ready for your tests, set `waitForOperatorsReady: false` (the default) and check only the operators you need.
- Non-essential operators are automatically scaled down to save resources. Only core operators remain active.

## Port 443 Already in Use

**Symptom:** `crc start` fails with `failed to expose port :443 ... bind: address already in use`.

**Cause:** Another process on the runner holds port 443, on some runner images a proxy on `127.0.0.2`. The action detects this, publishes the cluster ingress on port 9443 and redirects `127.0.0.1:443` to it, so console and route URLs are unchanged. Clients that reach the runner's other addresses must use port 9443.

## Connectivity Failures

**Symptom:** The job fails at the `Check connectivity to required services` step.

**Cause:** The OpenShift Mirror (`mirror.openshift.com`) is unreachable. This can happen during Red Hat maintenance windows, or when the mirror rate-limits a runner and answers `HTTP 403`.

The error line names the reason from the last attempt, for example `HTTP 503` (mirror-side outage or maintenance) or `curl exit 6` (DNS resolution failure on the runner).

**What to check:**

- Retried attempts are annotated with `::warning::` — a warning followed by success means the mirror recovered during the backoff.
- Check [Red Hat Status](https://status.redhat.com/) for ongoing incidents.
- With `imageBundleCache: true` (the default), an unreachable mirror is a warning and the CRC binary and bundle come from the Quay image cache instead.
- The GitHub API connectivity check is non-fatal — a warning is logged but the job continues.
- If the mirror is consistently down, you can use `disableConnectivityCheck: true` to skip the check, but the download step will still fail if the mirror is actually unreachable.

## Unsupported Ubuntu/OCP pairing

**Symptom:** The job fails almost immediately with `OpenShift <version> is not supported on ubuntu-26.04`.

**Cause:** On the `ubuntu-26.04` image, OCP versions older than `4.22` fail SSH during CRC start.

**Mitigations:**

- Use `desiredOCPVersion: 4.22` or later, or `latest`.
- To test older OCP versions, pin the job to `ubuntu-24.04` instead of tracking `ubuntu-latest` (see [Runner Requirements](./runners.md)).
