#!/bin/sh
set -u
echo "Distribution: $(. /etc/os-release; echo "$PRETTY_NAME")"
getconf GNU_LIBC_VERSION 2>/dev/null || echo 'GNU libc unavailable'
echo 'Mihomo binary:'
if /cat-runtime/usr/bin/verge-mihomo -v >/tmp/mihomo.out 2>/tmp/mihomo.err; then
  head -n 1 /tmp/mihomo.out
else
  echo 'Mihomo failed to start'; head -n 3 /tmp/mihomo.err
fi
echo 'GUI executable dependency probe:'
export LD_LIBRARY_PATH=/cat-runtime/usr/lib:/cat-runtime/usr/lib64
if ldd /cat-runtime/usr/bin/clash-verge >/tmp/ldd.out 2>&1; then
  if grep -Eq 'not found|version .* not found|Error relocating' /tmp/ldd.out; then
    grep -E 'not found|version .* not found|Error relocating' /tmp/ldd.out | sort -u | head -n 12
    echo 'RESULT: missing or incompatible libraries'
  else
    echo 'RESULT: ldd found no missing library; graphical startup is not tested'
  fi
else
  echo 'RESULT: loader or library incompatibility'
  head -n 8 /tmp/ldd.out
fi
