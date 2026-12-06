#!/usr/bin/env bash
set -u

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd -P)
# shellcheck source=../../lib/common.sh
. "$ROOT/lib/common.sh"
# shellcheck source=../../lib/args.sh
. "$ROOT/lib/args.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf 'ok - %s\n' "$1"; }
not_ok() { fail=$((fail + 1)); printf 'not ok - %s\n' "$1"; }
assert_eq() {
  if [ "$1" = "$2" ]; then ok "$3"; else not_ok "$3 (expected '$2', got '$1')"; fi
}

if parse_install_args --user alice --password secret --display both --gpu virgl --apps 'firefox, vlc' --yes; then
  ok 'parses valid options'
else
  not_ok 'parses valid options'
fi
assert_eq "$OPT_USER" 'alice' 'sets user'
assert_eq "$OPT_DISPLAY" 'both' 'sets display'
assert_eq "$OPT_GPU" 'virgl' 'sets gpu'
assert_eq "$OPT_APPS" 'firefox,vlc' 'normalizes apps'
assert_eq "$OPT_YES" '1' 'sets yes'
assert_eq "$OPT_MIRROR" 'http://azure.archive.ubuntu.com/ubuntu/' 'sets the default mirror'

if parse_install_args --minimal --yes; then
  ok 'parses --minimal'
else
  not_ok 'parses --minimal'
fi
assert_eq "$OPT_APPS" '' 'minimal clears apps'
assert_eq "$OPT_THEMES" '0' 'minimal disables themes'
assert_eq "$OPT_GPU" 'off' 'minimal disables gpu'

if parse_install_args --yes; then
  ok 'parses defaults'
else
  not_ok 'parses defaults'
fi
assert_eq "$OPT_APPS" 'firefox' 'defaults to firefox only'

if parse_install_args --apps 'vlc mpv' --yes; then
  ok 'parses space-separated apps'
else
  not_ok 'parses space-separated apps'
fi
assert_eq "$OPT_APPS" 'vlc,mpv' 'accepts space-separated apps'

if parse_install_args --gpu on --yes; then
  ok 'parses --gpu on'
else
  not_ok 'parses --gpu on'
fi
assert_eq "$OPT_GPU" 'virgl' 'maps --gpu on to virgl'

if parse_install_args --mode base --yes; then
  ok 'parses --mode base'
else
  not_ok 'parses --mode base'
fi
assert_eq "$OPT_MODE" 'base' 'sets base mode'

if parse_install_args --mode invalid >/dev/null 2>&1; then
  not_ok 'rejects unknown mode'
else
  ok 'rejects unknown mode'
fi

if parse_install_args --user Alice >/dev/null 2>&1; then
  not_ok 'rejects uppercase username'
else
  ok 'rejects uppercase username'
fi

if parse_install_args --display wayland >/dev/null 2>&1; then
  not_ok 'rejects unknown display'
else
  ok 'rejects unknown display'
fi

if [ "$fail" -ne 0 ]; then exit 1; fi
