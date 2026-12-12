#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
DATA="$ROOT/data"
export CAT_CLASH_AUTOSTART_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"
export CAT_CLASH_LAUNCHER="$ROOT/cat-clash"
umask 077
mkdir -p "$DATA/home" "$DATA/config" "$DATA/share" "$DATA/cache" "$DATA/state" "$DATA/tmp"
export HOME="$DATA/home" XDG_CONFIG_HOME="$DATA/config" XDG_DATA_HOME="$DATA/share" XDG_CACHE_HOME="$DATA/cache" XDG_STATE_HOME="$DATA/state" TMPDIR="$DATA/tmp"
exec "$ROOT/runtime/AppRun" "$@"
