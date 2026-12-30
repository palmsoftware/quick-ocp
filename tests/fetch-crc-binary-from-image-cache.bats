#!/usr/bin/env bats

SCRIPT="$BATS_TEST_DIRNAME/../scripts/fetch-crc-binary-from-image-cache.sh"

setup() {
  TEST_ROOT=$(mktemp -d)
  export TEST_ROOT
  mkdir -p "$TEST_ROOT/bin" "$TEST_ROOT/layer/cache"
  export OCP_VERSION=5.0

  echo "crc tarball" >"$TEST_ROOT/layer/cache/crc-binary.tar.xz"
  tar -czf "$TEST_ROOT/layer.tar.gz" -C "$TEST_ROOT/layer" cache/crc-binary.tar.xz

  cat >"$TEST_ROOT/bin/sha256sum" <<'EOF'
#!/usr/bin/env bash
if [ -x /usr/bin/sha256sum ]; then
  exec /usr/bin/sha256sum "$1"
fi
exec shasum -a 256 "$1"
EOF
  cat >"$TEST_ROOT/bin/uname" <<'EOF'
#!/usr/bin/env bash
echo x86_64
EOF
  cat >"$TEST_ROOT/bin/curl" <<'EOF'
#!/usr/bin/env bash
output=""
url=""
while (($#)); do
  case "$1" in
    -o)
      output=$2
      shift
      ;;
    https://*) url=$1 ;;
  esac
  shift
done
echo "$url" >>"$TEST_ROOT/urls"
case "$url" in
  */manifests/*) cp "$TEST_ROOT/manifest.json" "$output" ;;
  */blobs/sha256:config) cp "$TEST_ROOT/config.json" "$output" ;;
  */blobs/*) cp "$TEST_ROOT/layer.tar.gz" "$output" ;;
esac
EOF
  chmod +x "$TEST_ROOT/bin/"*
  export PATH="$TEST_ROOT/bin:$PATH"

  digest="sha256:$(sha256sum "$TEST_ROOT/layer.tar.gz" | awk '{print $1}')"
  cat >"$TEST_ROOT/manifest.json" <<JSON
{"config":{"digest":"sha256:config"},
 "layers":[{"digest":"sha256:base"},{"digest":"$digest"}]}
JSON
  cat >"$TEST_ROOT/config.json" <<'JSON'
{"config":{"Labels":{"crc_version":"2.66.0"}},
 "history":[{"created_by":"base"},
            {"created_by":"ARG OCP_VERSION","empty_layer":true},
            {"created_by":"COPY /cache/crc-binary.tar.xz . # buildkit"}]}
JSON
}

teardown() {
  rm -rf "$TEST_ROOT"
}

@test "writes the CRC tarball from its image layer" {
  run bash "$SCRIPT" 2.66.0 "$TEST_ROOT/out.tar.xz"

  [ "$status" -eq 0 ]
  [ "$(cat "$TEST_ROOT/out.tar.xz")" = "crc tarball" ]
  grep -q '/manifests/5.0-amd64$' "$TEST_ROOT/urls"
}

@test "latest uses the newest pinned minor" {
  export OCP_VERSION=latest

  run bash "$SCRIPT" latest "$TEST_ROOT/out.tar.xz"

  [ "$status" -eq 0 ]
  grep -q '/manifests/5.0-amd64$' "$TEST_ROOT/urls"
}

@test "rejects an image holding a different CRC version" {
  run bash "$SCRIPT" 2.67.0 "$TEST_ROOT/out.tar.xz"

  [ "$status" -eq 1 ]
  [[ "$output" == *"holds CRC 2.66.0, not 2.67.0"* ]]
  [ ! -e "$TEST_ROOT/out.tar.xz" ]
}

@test "rejects a layer that does not match its digest" {
  echo corrupt >>"$TEST_ROOT/layer.tar.gz"

  run bash "$SCRIPT" 2.66.0 "$TEST_ROOT/out.tar.xz"

  [ "$status" -eq 1 ]
  [[ "$output" == *"layer digest mismatch"* ]]
  [ ! -e "$TEST_ROOT/out.tar.xz" ]
}
