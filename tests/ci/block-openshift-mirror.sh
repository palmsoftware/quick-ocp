#!/bin/bash
set -euo pipefail

# CI only: makes mirror.openshift.com answer HTTP 403 to everything on this
# runner, as it does to some runner IPs, so the image cache fallback can be
# tested on demand. Modifies /etc/hosts, the system CA store and iptables, so
# run it only on a disposable runner.
#
# Requires:
#   MIRROR_LOG - file that records each request the fake mirror rejects

: "${MIRROR_LOG:?}"
# CRC needs port 443 on the host, so the fake mirror listens elsewhere and only
# traffic for its own loopback address is redirected to it. Some runner images
# run a proxy on 127.0.0.2:443, so that address is avoided.
MIRROR_IP=127.0.0.77
MIRROR_PORT=8443
CERT_DIR=$(mktemp -d)

openssl req -x509 -newkey rsa:2048 -nodes -days 1 \
  -subj /CN=mirror.openshift.com \
  -addext subjectAltName=DNS:mirror.openshift.com \
  -keyout "$CERT_DIR/key.pem" -out "$CERT_DIR/cert.pem"
sudo cp "$CERT_DIR/cert.pem" /usr/local/share/ca-certificates/fake-openshift-mirror.crt
sudo update-ca-certificates

cat >"$CERT_DIR/server.py" <<'EOF'
import http.server
import ssl
import sys


class Forbidden(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_error(403)

    do_HEAD = do_GET


server = http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Forbidden)
context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain(sys.argv[2], sys.argv[3])
server.socket = context.wrap_socket(server.socket, server_side=True)
server.serve_forever()
EOF
nohup python3 "$CERT_DIR/server.py" "$MIRROR_PORT" "$CERT_DIR/cert.pem" "$CERT_DIR/key.pem" \
  >"$MIRROR_LOG" 2>&1 &

echo "$MIRROR_IP mirror.openshift.com" | sudo tee -a /etc/hosts
sudo iptables -t nat -A OUTPUT -p tcp -d "$MIRROR_IP" --dport 443 -j REDIRECT --to-ports "$MIRROR_PORT"

# Fail here, not after a long deployment, if the block is not in effect.
code=""
for _ in 1 2 3 4 5 6 7 8 9 10; do
  code=$(curl -sS -o /dev/null -w '%{http_code}' https://mirror.openshift.com/pub/ || true)
  [ "$code" = "403" ] && break
  sleep 1
done
if [ "$code" != "403" ]; then
  echo "::error::Expected HTTP 403 from the fake mirror, got '$code'"
  cat "$MIRROR_LOG"
  exit 1
fi
echo "mirror.openshift.com now answers HTTP 403"
