#!/usr/bin/env bash
# shellcheck disable=SC2034
set -u

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd -P)
# shellcheck source=../../lib/common.sh
. "$ROOT/lib/common.sh"
# shellcheck source=../../lib/menu.sh
. "$ROOT/lib/menu.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf 'ok - %s\n' "$1"; }
not_ok() { fail=$((fail + 1)); printf 'not ok - %s\n' "$1"; }
assert_eq() {
  if [ "$1" = "$2" ]; then ok "$3"; else not_ok "$3 (expected '$2', got '$1')"; fi
}

reset_menu() {
  OPT_THEMES=1
  OPT_THEMES_SET=0
  OPT_DISPLAY=x11
  OPT_DISPLAY_SET=0
  OPT_GPU=off
  OPT_GPU_SET=0
}

reset_menu
choose_options <<< $'1\n4\n4\n1\n1\nn\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox' 'browser only'
assert_eq "$OPT_DISPLAY" 'x11' 'display defaults to this phone'
assert_eq "$OPT_GPU" 'off' 'gpu defaults to off'
assert_eq "$OPT_THEMES" '0' 'themes off'

reset_menu
choose_options <<< $'3\n2\n3\n1\n1\ny\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox,chromium,vscode,vlc,mpv' 'both browsers, vscode, both players'
assert_eq "$OPT_THEMES" '1' 'themes on'

reset_menu
choose_options <<< $'4\n4\n4\n2\n2\nn\n' >/dev/null
assert_eq "$OPT_APPS" '' 'no apps'
assert_eq "$OPT_DISPLAY" 'vnc' 'can choose VNC'
assert_eq "$OPT_GPU" 'auto' 'can choose GPU auto'

reset_menu
choose_options <<< $'\n\n\n\n\n\n\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox' 'defaults to firefox'
assert_eq "$OPT_DISPLAY" 'x11' 'defaults to this phone'
assert_eq "$OPT_GPU" 'off' 'defaults to GPU off'
assert_eq "$OPT_THEMES" '1' 'defaults to themes on'

reset_menu
choose_options <<< $'9\nfirefox\n4\n4\n1\n1\nn\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox' 're-asks after invalid input'

reset_menu
if choose_options <<< $'q\n' >/dev/null; then
  not_ok 'cancel stops the setup'
else
  ok 'cancel stops the setup'
fi

if [ "$fail" -ne 0 ]; then exit 1; fi