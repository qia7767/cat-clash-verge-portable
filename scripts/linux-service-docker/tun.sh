#!/bin/sh
set -eu
[ -f /.dockerenv ] || { echo 'Must run inside an isolated Docker container' >&2; exit 1; }
mkdir -p /tmp/cat-tun-test
stack=${CAT_CLASH_TUN_STACK:-system}
case "$stack" in system|mips) ;; *) echo 'Unsupported TUN stack' >&2; exit 1;; esac
cat > /tmp/cat-tun-test/config.yaml <<EOF
mixed-port: 17897
allow-lan: false
mode: rule
log-level: info
ipv6: false
external-controller: 127.0.0.1:19091
tun:
  enable: true
  device: cattest0
  stack: $stack
  auto-route: true
  auto-detect-interface: false
  dns-hijack: []
rules:
  - MATCH,DIRECT
EOF
/mihomo -d /tmp/cat-tun-test -f /tmp/cat-tun-test/config.yaml >/tmp/cat-tun-test/core.log 2>&1 &
pid=$!
trap 'kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true' EXIT
i=0
while [ "$i" -lt 20 ]; do
  if [ -d /sys/class/net/cattest0 ]; then
    echo 'PASS: Mihomo created a TUN interface in the container'
    if grep -q '^cattest0[[:space:]]' /proc/net/route; then
      echo 'PASS: container routing includes the TUN interface'
    else
      echo 'NOTE: no TUN route visible in the main routing table; policy tables may be in use'
    fi
    exit 0
  fi
  if ! kill -0 "$pid" 2>/dev/null; then break; fi
  i=$((i + 1))
  sleep 0.5
done
echo 'FAIL: Mihomo did not create the test TUN interface'
tail -n 15 /tmp/cat-tun-test/core.log
exit 1
