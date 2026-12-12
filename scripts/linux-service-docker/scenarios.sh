#!/bin/sh
set -eu
[ -f /.dockerenv ] || { echo 'Must run inside an isolated Docker container' >&2; exit 1; }
root=/var/lib/clash-verge-service
runtime=/run/clash-verge-service
mkdir -p /tmp/test
cat > /tmp/test/script.sh <<'EOF'
systemctl() { cat /tmp/test/service-state; }
pgrep() { return 1; }
findmnt() { return 0; }
EOF
cat /input/purge.sh >> /tmp/test/script.sh
cat > /tmp/test/uninstall <<'EOF'
#!/bin/sh
echo called >> /tmp/test/uninstall-calls
printf not-found > /tmp/test/service-state
EOF
chmod 755 /tmp/test/uninstall
printf loaded > /tmp/test/service-state

# A real container without systemd must reject the operation before the uninstaller.
if sh /tmp/test/script.sh 1000 /tmp/test/uninstall >/tmp/test/out 2>/tmp/test/err; then
  echo 'FAIL: non-systemd environment accepted'; exit 1
fi
grep -q 'requires systemd' /tmp/test/err
test ! -e /tmp/test/uninstall-calls
echo 'PASS non-systemd: refused before uninstall'

if grep -qi '^ID=alpine' /etc/os-release; then
  echo 'SKIP simulated systemd: Alpine uses OpenRC and BusyBox'
  exit 0
fi

# Simulated systemd: these exercises test the actual cleanup script, not PID 1.
mkdir -p /run/systemd/system "$root/users/1000/runtime" "$root/users/1001" "$runtime"
printf test > "$root/users/1000/runtime/config.yaml"
if sh /tmp/test/script.sh 1000 /tmp/test/uninstall >/tmp/test/out 2>/tmp/test/err; then
  echo 'FAIL: other user was not protected'; exit 1
fi
grep -q 'Another user has service data' /tmp/test/err
test ! -e /tmp/test/uninstall-calls
test -f "$root/users/1000/runtime/config.yaml"
echo 'PASS simulated systemd: other user prevents uninstall'

rmdir "$root/users/1001"
if ! sh /tmp/test/script.sh 1000 /tmp/test/uninstall >/tmp/test/out 2>/tmp/test/err; then
  echo 'FAIL simulated systemd: cleanup failed'; cat /tmp/test/err; exit 1
fi
grep -q '^CAT_CLASH_SERVICE_UNINSTALLED$' /tmp/test/out
test "$(wc -l </tmp/test/uninstall-calls)" -eq 1
test ! -e "$root" && test ! -e "$runtime"
echo 'PASS simulated systemd: one uninstall call and runtime data removed'

mkdir -p /tmp/test/outside
ln -s /tmp/test/outside "$root"
printf loaded > /tmp/test/service-state
if sh /tmp/test/script.sh 1000 /tmp/test/uninstall >/tmp/test/out 2>/tmp/test/err; then
  echo 'FAIL: symlink accepted'; exit 1
fi
grep -q 'Refusing a symbolic link' /tmp/test/err
test "$(wc -l </tmp/test/uninstall-calls)" -eq 1
test -d /tmp/test/outside
echo 'PASS simulated systemd: symlink rejected before uninstall'
