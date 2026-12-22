#!/usr/bin/env bats

SCRIPT="$BATS_TEST_DIRNAME/../scripts/fetch-ocp-crc-version.sh"

setup() {
  TEST_ROOT=$(mktemp -d)
  mkdir -p "$TEST_ROOT/bin"

  # Offline fixture for the GitHub releases API. Keep releases out of
  # chronological order so the test also covers the script's sort.
  cat >"$TEST_ROOT/releases.json" <<'EOF'
[
  {
    "tag_name": "v2.65.0",
    "name": "2.65.0-5.0.0",
    "published_at": "2026-11-13T09:20:48Z",
    "body": "- OpenShift 5.0.0"
  },
  {
    "tag_name": "v2.64.0",
    "name": "2.64.0-4.22.14",
    "published_at": "2026-09-24T05:17:21Z",
    "body": "- OpenShift 4.22.14"
  },
  {
    "tag_name": "v2.66.0",
    "name": "2.66.0-5.0.3",
    "published_at": "2026-12-18T14:19:18Z",
    "body": "- OpenShift 5.0.3"
  }
]
EOF

  cat >"$TEST_ROOT/bin/curl" <<'EOF'
#!/usr/bin/env bash
cat "$TEST_ROOT/releases.json"
EOF
  chmod +x "$TEST_ROOT/bin/curl"

  export TEST_ROOT
  export PATH="$TEST_ROOT/bin:$PATH"
  unset GITHUB_TOKEN
}

teardown() {
  rm -rf "$TEST_ROOT"
}

@test "resolves OCP 5.0 to CRC 2.66.0" {
  run bash "$SCRIPT" 5.0

  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "2.66.0" ]
}

@test "does not let the newer OCP 5.0 release leak into OCP 4.22" {
  run bash "$SCRIPT" 4.22

  [ "$status" -eq 0 ]
  [ "${lines[${#lines[@]}-1]}" = "2.64.0" ]
}
