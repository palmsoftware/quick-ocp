#!/bin/bash
set -eo pipefail

# Fetches the CRC release tarball from the Quay image cache, for runners the
# OpenShift mirror rejects (it answers 403 for some runner IPs for the whole
# job, so retrying does not help).
#
# Only the image layer holding the tarball (~40 MB) is downloaded, through the
# registry API: this runs before disk cleanup, when pulling the whole ~7 GB
# image is not safe.
#
# Usage: fetch-crc-binary-from-image-cache.sh <crc-version> <destination>
#
# Requires:
#   OCP_VERSION - the OCP minor (e.g. 4.20), or "latest"
# Optional:
#   PINS_FILE   - path to crc-version-pins.json

CRC_VERSION="$1"
DESTINATION="$2"
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
PINS_FILE="${PINS_FILE:-${SCRIPT_DIR}/../crc-version-pins.json}"
REGISTRY_URL="https://quay.io/v2/bapalm/quick-ocp-cache"

fail() {
  echo "::error::Image cache fallback for the CRC binary failed: $*"
  exit 1
}

if [ -z "$CRC_VERSION" ] || [ -z "$DESTINATION" ]; then
  fail "usage: $0 <crc-version> <destination>"
fi

ARCH=$(uname -m | sed 's/x86_64/amd64/;s/aarch64/arm64/')

# There is no "latest" image tag, so use the newest pinned minor.
TAG_MINOR="${OCP_VERSION:-}"
if [ "$TAG_MINOR" = "latest" ]; then
  TAG_MINOR=$(jq -r '.version_pins | keys[] | select(. != "latest")' "$PINS_FILE" | sort -t. -k1,1n -k2,2n | tail -1)
fi
if [ -z "$TAG_MINOR" ]; then
  fail "OCP_VERSION env var is required"
fi

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

fetch() {
  curl -fsSL --retry 3 "$@"
}

echo "=== Fetching the CRC binary from the image cache (${TAG_MINOR}-${ARCH}) ==="
fetch -H 'Accept: application/vnd.oci.image.manifest.v1+json,application/vnd.docker.distribution.manifest.v2+json' \
  -o "$WORK_DIR/manifest.json" "${REGISTRY_URL}/manifests/${TAG_MINOR}-${ARCH}" ||
  fail "no image ${TAG_MINOR}-${ARCH}"

CONFIG_DIGEST=$(jq -r '.config.digest // empty' "$WORK_DIR/manifest.json")
[ -n "$CONFIG_DIGEST" ] || fail "unexpected manifest for ${TAG_MINOR}-${ARCH}"
fetch -o "$WORK_DIR/config.json" "${REGISTRY_URL}/blobs/${CONFIG_DIGEST}" ||
  fail "could not read the image config"

IMAGE_CRC_VERSION=$(jq -r '.config.Labels.crc_version // empty' "$WORK_DIR/config.json")
if [ "$CRC_VERSION" != "latest" ] && [ "$IMAGE_CRC_VERSION" != "$CRC_VERSION" ]; then
  fail "image ${TAG_MINOR}-${ARCH} holds CRC ${IMAGE_CRC_VERSION:-unknown}, not ${CRC_VERSION}"
fi

# Non-empty history entries line up one to one with the manifest layers.
LAYER_DIGEST=$(jq -r --slurpfile manifest "$WORK_DIR/manifest.json" '
  [.history[] | select(.empty_layer != true) | .created_by]
  | map(startswith("COPY /cache/crc-binary.tar.xz")) | index(true) as $i
  | if $i == null then empty else $manifest[0].layers[$i].digest end' "$WORK_DIR/config.json")
[ -n "$LAYER_DIGEST" ] || fail "no CRC binary layer in ${TAG_MINOR}-${ARCH}"

fetch -o "$WORK_DIR/layer" "${REGISTRY_URL}/blobs/${LAYER_DIGEST}" ||
  fail "could not download the CRC binary layer"
ACTUAL_DIGEST="sha256:$(sha256sum "$WORK_DIR/layer" | awk '{print $1}')"
[ "$ACTUAL_DIGEST" = "$LAYER_DIGEST" ] ||
  fail "layer digest mismatch: expected ${LAYER_DIGEST}, got ${ACTUAL_DIGEST}"

tar -xf "$WORK_DIR/layer" -C "$WORK_DIR" cache/crc-binary.tar.xz ||
  fail "could not extract the CRC binary from its layer"
mv "$WORK_DIR/cache/crc-binary.tar.xz" "$DESTINATION"
echo "Fetched CRC ${IMAGE_CRC_VERSION} from the image cache (layer digest verified)"
