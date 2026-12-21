# OpenShift and CRC Version Selection

## OpenShift Version Selection

You can control which OpenShift version is deployed by setting the `desiredOCPVersion` input variable. For example:

```yaml
with:
  desiredOCPVersion: 4.20
```

- The default is `latest`, which will use the most recent supported version. If you omit `desiredOCPVersion`, you will get the latest version. An explicitly empty value (`desiredOCPVersion: ''`) is rejected.
- Supported values are `4.20`, `4.21`, `4.22`, `5.0`, and `latest`. `latest` follows the newest CRC release, which is currently CRC `2.66.0` with OpenShift `5.0.3`.
- `4.18` and `4.19` are deprecated and accepted as aliases for `4.20`. The action emits a GitHub Actions warning and continues with `4.20`; any `crcVersion` override supplied with them is ignored.

**Note:** YAML parsers interpret `4.20` as a floating-point number and convert it to `4.2`. Likewise, `5.0` is parsed as the integer `5`. The action automatically normalizes both back (`4.20`, `5.0`), so you don't need to quote version numbers in your workflow files.

For more details, see [`action.yml`](../action.yml) and the [reusable workflow examples](../.github/workflows/reusable-ocp-tests.yml).

## CRC Version Control

### Version Pinning

To ensure stability and avoid issues with specific CRC releases, this action uses a version pinning mechanism. The [`crc-version-pins.json`](../crc-version-pins.json) file maps OCP versions to specific known-good CRC versions.

**How it works:**

1. Deprecated OCP version aliases are resolved first (currently, `4.18` and `4.19` map to `4.20`)
2. The action checks `crc-version-pins.json` for the effective OCP version
3. If a specific CRC version is pinned (not set to `"auto"`), that version is used
4. If set to `"auto"`, the action queries the GitHub API for the latest CRC release supporting that OCP version
5. Known issues with specific versions are documented in the `known_issues` section

**Example from `crc-version-pins.json`:**

```json
{
  "deprecated_versions": {
    "4.18": "4.20",
    "4.19": "4.20"
  },
  "version_pins": {
    "latest": "auto",
    "4.20": "auto",
    "4.21": "auto",
    "4.22": "auto",
    "5.0": "auto"
  },
  "known_issues": {
    "4.19": {
      "broken_versions": ["2.55.0", "2.55.1"],
      "issue": "https://github.com/crc-org/crc/issues/4981",
      "description": "CRC 2.55.x with bundle 4.19.13 has expired kube-scheduler certificates",
      "working_version": "2.54.0",
      "bundle_version": "4.19.8"
    }
  }
}
```

**Note:** Versions set to `"auto"` (latest, 4.20, 4.21, 4.22, 5.0) automatically fetch the latest compatible CRC version from GitHub API. The historical 4.19 certificate issue remains documented under `known_issues` for reference.

### Explicit CRC Version Override

You can also explicitly specify a CRC version, which overrides both version pinning and automatic detection:

```yaml
with:
  desiredOCPVersion: 4.20
  crcVersion: '<compatible CRC version>'
```

This is useful for:

- Testing specific CRC versions
- Working around newly discovered issues before pins are updated
- Ensuring reproducibility in CI/CD pipelines

For deprecated `desiredOCPVersion` values (`4.18` and `4.19`), the action maps the request to `4.20` and ignores `crcVersion` so it cannot select a bundle for the deprecated version.

**Priority order:**

1. Explicit `crcVersion` input (highest priority, except for deprecated aliases)
2. Pinned version in `crc-version-pins.json`
3. Automatic detection via GitHub API (lowest priority)
