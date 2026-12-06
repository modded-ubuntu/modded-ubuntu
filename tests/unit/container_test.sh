#!/usr/bin/env bash
set -u

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd -P)
# shellcheck source=../../lib/common.sh
. "$ROOT/lib/common.sh"
# shellcheck source=../../lib/container.sh
. "$ROOT/lib/container.sh"
# shellcheck source=../../lib/desktop.sh
. "$ROOT/lib/desktop.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf 'ok - %s\n' "$1"; }
not_ok() { fail=$((fail + 1)); printf 'not ok - %s\n' "$1"; }
assert_eq() {
  if [ "$1" = "$2" ]; then ok "$3"; else not_ok "$3 (expected '$2', got '$1')"; fi
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat >"$tmp/bin/proot-distro" <<'EOF'
#!/bin/sh
if [ "$1" = list ] && [ "$2" = -q ]; then
  printf 'ubuntu\n'
  exit 0
fi
exit 1
EOF
chmod +x "$tmp/bin/proot-distro"
PATH="$tmp/bin:$PATH"

if container_exists ubuntu; then ok 'container_exists finds ubuntu'; else not_ok 'container_exists finds ubuntu'; fi
if container_exists debian; then not_ok 'container_exists rejects debian'; else ok 'container_exists rejects debian'; fi

export MODDED_RUN_DIR="$tmp/run"
export MODDED_STATE_DIR="$tmp/state"
mkdir -p "$MODDED_RUN_DIR" "$MODDED_STATE_DIR"
write_bootstrap_env alice 'secret' xfce x11 'firefox,chromium' 1 0 0 'http://azure.archive.ubuntu.com/ubuntu/' source
if grep -q "^MODDED_USER=alice$" "$MODDED_RUN_DIR/bootstrap.env"; then
  ok 'write_bootstrap_env writes the user'
else
  not_ok 'write_bootstrap_env writes the user'
fi
if ( . "$MODDED_RUN_DIR/bootstrap.env"; [ "$MODDED_APPS" = 'firefox,chromium' ] ); then
  ok 'write_bootstrap_env round-trips the app list'
else
  not_ok 'write_bootstrap_env round-trips the app list'
fi

assert_eq "$(display_number x11)" ':0' 'display_number maps x11 to :0'
assert_eq "$(display_number vnc)" ':1' 'display_number maps vnc to :1'

if app_supported firefox && app_supported mpv; then
  ok 'app_supported accepts known apps'
else
  not_ok 'app_supported accepts known apps'
fi
if app_supported code; then
  not_ok 'app_supported rejects aliases'
else
  ok 'app_supported rejects aliases'
fi
case "$(apps_list)" in
  *firefox*"mu apps install"*) ok 'apps_list names apps and the install command' ;;
  *) not_ok 'apps_list names apps and the install command' ;;
esac

if [ "$fail" -ne 0 ]; then exit 1; fi