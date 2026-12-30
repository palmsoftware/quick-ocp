#!/bin/bash
set -e

OCP_VERSION="$1"
ACTION_PATH="$2"

# Strip patch version (4.22.1 -> 4.22) so install-oc-tools uses the
# latest-4.X channel instead of trying an exact version that may not
# exist on the mirror yet.
OCP_MINOR_VERSION=$(echo "$OCP_VERSION" | cut -d. -f1,2)

echo "=== Installing OpenShift CLI tools ==="
echo "Disk usage before tool installation:"
df -h

if ! sudo "$ACTION_PATH/scripts/install-oc-tools.sh" --latest "$OCP_MINOR_VERSION"; then
  # install-oc-tools downloads from the OpenShift mirror. CRC ships its own oc,
  # which acts as kubectl when invoked by that name.
  CRC_OC="$HOME/.crc/bin/oc/oc"
  if [ ! -x "$CRC_OC" ]; then
    echo "::error::Could not install oc from the OpenShift mirror, and CRC has no bundled oc at $CRC_OC"
    exit 1
  fi
  echo "::warning::Could not install oc from the OpenShift mirror, using the oc bundled with CRC"
  sudo install -m 0755 "$CRC_OC" /usr/local/bin/oc
  sudo ln -sf oc /usr/local/bin/kubectl
fi

echo "=== Cleaning up after tool installation ==="
# Clean up any downloaded archives
sudo rm -rf /tmp/openshift-* /tmp/oc-* /tmp/kubectl-* 2>/dev/null || true

echo "Disk usage after tool installation and cleanup:"
df -h
