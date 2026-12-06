#!/usr/bin/env bash
set -u

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd -P)
# shellcheck source=../../lib/common.sh
. "$ROOT/lib/common.sh"

pass=0
fail=0

ok() { pass=$((pass + 1)); printf 'ok - %s\n' "$1"; }
not_ok() { fail=$((fail + 1)); printf 'not ok - %s\n' "$1"; }

assert_eq() {
  if [ "$1" = "$2" ]; then ok "$3"; else not_ok "$3 (expected '$2', got '$1')"; fi
}

assert_true() {
  if "$@"; then ok "$1"; else not_ok "$1"; fi
}

assert_false() {
  if "$@"; then not_ok "$1"; else ok "$1"; fi
}

assert_true version_ge 5.11.0 5.0.0
assert_false version_ge 4.9.9 5.0.0
assert_true version_ge 5.0.0 5.0.0
assert_true validate_username alice
assert_true validate_username bob_1
assert_false validate_username Alice
assert_false validate_username root
assert_false validate_username 'a b'
assert_true validate_display x11
assert_false validate_display wayland
assert_true validate_gpu virgl
assert_true validate_gpu on
assert_false validate_gpu nvidia
assert_eq "$(normalize_list 'firefox, chromium,,vlc')" 'firefox,chromium,vlc' 'normalize_list trims empties'

if [ "$fail" -ne 0 ]; then exit 1; fi
