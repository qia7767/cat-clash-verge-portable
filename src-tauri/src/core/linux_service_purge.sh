set -eu
PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH
for tool in systemctl pgrep stat findmnt rm; do
  command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done
[ -d /run/systemd/system ] || { echo 'Complete uninstall currently requires systemd' >&2; exit 1; }
uid="$1"
uninstaller="$2"
case "$uid" in ''|*[!0-9]*) echo 'Invalid user identity' >&2; exit 1;; esac
[ -f "$uninstaller" ] && [ -x "$uninstaller" ] && [ ! -L "$uninstaller" ] || { echo 'Invalid service uninstaller' >&2; exit 1; }
root=/var/lib/clash-verge-service
runtime=/run/clash-verge-service
check_data_safety() {
  for dir in "$root" "$runtime"; do
    [ ! -L "$dir" ] || { echo "Refusing a symbolic link: $dir" >&2; return 1; }
    if [ -e "$dir" ]; then
      [ -d "$dir" ] && [ "$(stat -c %u "$dir")" = 0 ] || { echo "Unexpected owner or type: $dir" >&2; return 1; }
    fi
  done
  if [ -e "$root/users" ] || [ -L "$root/users" ]; then
    [ -d "$root/users" ] && [ ! -L "$root/users" ] || { echo 'Unexpected users directory' >&2; return 1; }
    for entry in "$root"/users/* "$root"/users/.[!.]* "$root"/users/..?*; do
      [ -e "$entry" ] || [ -L "$entry" ] || continue
      [ "${entry##*/}" = "$uid" ] || { echo 'Another user has service data; refusing shared cleanup' >&2; return 1; }
    done
  fi
  mounts=$(findmnt -rn -o TARGET) || { echo 'Cannot inspect mounts' >&2; return 1; }
  if ! printf '%s\n' "$mounts" | while IFS= read -r mount; do
    case "$mount/" in "$root/"*|"$runtime/"*) exit 1;; esac
  done; then
    echo 'A mount exists within a service directory' >&2; return 1
  fi
}
check_data_safety
status=0
"$uninstaller" || status=$?
state=$(systemctl show clash-verge-service.service -p LoadState --value 2>/dev/null || true)
[ "$state" = not-found ] || { echo 'Service is still registered or cannot be inspected' >&2; exit 1; }
# The caller uses this marker to restart Sidecar even if the later cleanup fails.
printf '%s\n' CAT_CLASH_SERVICE_UNINSTALLED
[ "$status" = 0 ] || { echo "Uninstaller returned status $status" >&2; exit "$status"; }
if pgrep -f '^/var/lib/clash-verge-service/(bin|cores)/' >/dev/null; then
  echo 'A service-owned process is still running' >&2; exit 1
else
  result=$?
  [ "$result" = 1 ] || { echo 'Cannot inspect service processes' >&2; exit 1; }
fi
check_data_safety
rm -rf --one-file-system -- "$root" "$runtime"
