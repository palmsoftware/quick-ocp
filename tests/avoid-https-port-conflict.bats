#!/usr/bin/env bats

SCRIPT="$BATS_TEST_DIRNAME/../scripts/avoid-https-port-conflict.sh"

setup() {
  TEST_ROOT=$(mktemp -d)
  export TEST_ROOT
  mkdir -p "$TEST_ROOT/bin"

  cat >"$TEST_ROOT/bin/sudo" <<'EOF'
#!/usr/bin/env bash
exec "$@"
EOF
  cat >"$TEST_ROOT/bin/ss" <<'EOF'
#!/usr/bin/env bash
if [ -n "${MOCK_LISTENER:-}" ]; then
  echo "LISTEN 0 4096 127.0.0.2:443 0.0.0.0:* users:((\"$MOCK_LISTENER\",pid=1,fd=4))"
fi
EOF
  cat >"$TEST_ROOT/bin/crc" <<'EOF'
#!/usr/bin/env bash
echo "crc $*" >>"$TEST_ROOT/calls"
EOF
  # -C (check) succeeds only when MOCK_RULE_EXISTS is set.
  cat >"$TEST_ROOT/bin/iptables" <<'EOF'
#!/usr/bin/env bash
if [ "$3" = "-C" ]; then
  [ -n "${MOCK_RULE_EXISTS:-}" ]
  exit
fi
echo "iptables $*" >>"$TEST_ROOT/calls"
EOF
  chmod +x "$TEST_ROOT/bin/"*
  export PATH="$TEST_ROOT/bin:$PATH"
}

teardown() {
  rm -rf "$TEST_ROOT"
}

@test "changes nothing when port 443 is free" {
  run bash "$SCRIPT"

  [ "$status" -eq 0 ]
  [ ! -e "$TEST_ROOT/calls" ]
}

@test "ignores a listener that is crc itself" {
  export MOCK_LISTENER=crc

  run bash "$SCRIPT"

  [ "$status" -eq 0 ]
  [ ! -e "$TEST_ROOT/calls" ]
}

@test "moves the ingress and redirects loopback when another process holds 443" {
  export MOCK_LISTENER=outbound-proxy

  run bash "$SCRIPT"

  [ "$status" -eq 0 ]
  [[ "$output" == *"outbound-proxy"* ]]
  grep -qx 'crc config set ingress-https-port 9443' "$TEST_ROOT/calls"
  grep -qx 'iptables -t nat -I OUTPUT -p tcp -d 127.0.0.1 --dport 443 -j REDIRECT --to-ports 9443' "$TEST_ROOT/calls"
}

@test "does not add the redirect twice" {
  export MOCK_LISTENER=outbound-proxy
  export MOCK_RULE_EXISTS=1

  run bash "$SCRIPT"

  [ "$status" -eq 0 ]
  ! grep -q '^iptables' "$TEST_ROOT/calls"
}
