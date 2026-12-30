#!/bin/bash
set -eo pipefail

# crc start publishes the cluster ingress on port 443 of every host address and
# fails if anything holds that port on any of them. Some runner images run a
# proxy on 127.0.0.2:443. When the port is taken, have CRC publish the ingress
# elsewhere and redirect the loopback address that the cluster hostnames resolve
# to, so console and route URLs keep working and the other listener is left
# alone.

ALTERNATE_PORT=9443

# A leftover crc daemon is not a conflict: crc reuses its own ports.
listeners=$(sudo ss -Hltnp 'sport = :443' | grep -v '"crc"' || true)
if [ -z "$listeners" ]; then
  echo "Port 443 is free"
  exit 0
fi

echo "::warning::Port 443 is already in use on this runner, publishing the cluster ingress on ${ALTERNATE_PORT} and redirecting 127.0.0.1:443 to it"
echo "$listeners"
crc config set ingress-https-port "$ALTERNATE_PORT"

# Inserted first so no rule already in the chain takes the traffic.
rule=(OUTPUT -p tcp -d 127.0.0.1 --dport 443 -j REDIRECT --to-ports "$ALTERNATE_PORT")
sudo iptables -t nat -C "${rule[@]}" 2>/dev/null || sudo iptables -t nat -I "${rule[@]}"
