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

OPT_THEMES=1
OPT_THEMES_SET=0
choose_options <<< $'1\n4\n4\nn\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox' 'browser only'
assert_eq "$OPT_THEMES" '0' 'themes off'

OPT_THEMES=1
OPT_THEMES_SET=0
choose_options <<< $'3\n2\n3\ny\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox,chromium,vscode,vlc,mpv' 'both browsers, vscode, both players'
assert_eq "$OPT_THEMES" '1' 'themes on'

OPT_THEMES=1
OPT_THEMES_SET=0
choose_options <<< $'\n\n\n\n\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox' 'defaults to firefox'
assert_eq "$OPT_THEMES" '1' 'defaults to themes on'

OPT_THEMES=1
OPT_THEMES_SET=0
choose_options <<< $'9\nfirefox\n4\n4\nn\n' >/dev/null
assert_eq "$OPT_APPS" 'firefox' 're-asks after invalid input'

OPT_THEMES=1
OPT_THEMES_SET=0
if choose_options <<< $'q\n' >/dev/null; then
  not_ok 'cancel stops the setup'
else
  ok 'cancel stops the setup'
fi

if [ "$fail" -ne 0 ]; then exit 1; fi