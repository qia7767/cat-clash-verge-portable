#!/bin/sh
set -eu

# Run from any directory. The only host mounts are explicitly read-only.
project=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd -P)
tests="$project/scripts/linux-service-docker"
runtime=${CAT_CLASH_RUNTIME:-"$HOME/Applications/Cat-Clash/runtime"}
images=${CAT_CLASH_TEST_IMAGES:-"debian:12-slim ubuntu:24.04 alpine:3.20"}

for image in $images; do
  echo "=== $image: isolated service cleanup ==="
  docker run --rm --network none --cap-drop ALL --security-opt no-new-privileges \
    --read-only --tmpfs /tmp:rw,exec,nosuid,size=16m \
    --tmpfs /run:rw,nosuid,size=16m --tmpfs /var/lib:rw,nosuid,size=32m \
    --mount "type=bind,src=$project/src-tauri/src/core/linux_service_purge.sh,dst=/input/purge.sh,readonly" \
    --mount "type=bind,src=$tests/scenarios.sh,dst=/input/scenarios.sh,readonly" \
    "$image" /bin/sh /input/scenarios.sh

  if [ -d "$runtime/usr/bin" ]; then
    if [ -c /dev/net/tun ]; then
      for stack in system mips; do
        echo "=== $image: $stack TUN in an isolated network namespace ==="
        docker run --rm --network none --cap-drop ALL --cap-add NET_ADMIN \
          --security-opt no-new-privileges --device /dev/net/tun \
          --read-only --tmpfs /tmp:rw,exec,nosuid,size=32m \
          --env "CAT_CLASH_TUN_STACK=$stack" \
          --mount "type=bind,src=$runtime/usr/bin/verge-mihomo,dst=/mihomo,readonly" \
          --mount "type=bind,src=$tests/tun.sh,dst=/input/tun.sh,readonly" \
          "$image" /bin/sh /input/tun.sh
      done
    else
      echo 'SKIP TUN: /dev/net/tun is unavailable on the host'
    fi
    echo "=== $image: bundled executable dependencies ==="
    docker run --rm --network none --cap-drop ALL --security-opt no-new-privileges \
      --user "$(id -u):$(id -g)" --read-only --tmpfs /tmp:rw,nosuid,size=16m \
      --mount "type=bind,src=$runtime,dst=/cat-runtime,readonly" \
      --mount "type=bind,src=$tests/dependencies.sh,dst=/input/dependencies.sh,readonly" \
      "$image" /bin/sh /input/dependencies.sh
  else
    echo "SKIP executable dependencies: set CAT_CLASH_RUNTIME to an extracted runtime"
  fi
done
