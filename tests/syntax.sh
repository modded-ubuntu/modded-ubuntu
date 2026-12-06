#!/usr/bin/env bash
set -u
ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
fail=0
for f in "$ROOT/install.sh" "$ROOT/modded" "$ROOT"/lib/*.sh "$ROOT"/tests/run.sh "$ROOT"/tests/unit/*.sh; do
  [ -f "$f" ] || continue
  if bash -n "$f"; then
    printf 'OK %s\n' "${f#"$ROOT/"}"
  else
    printf 'FAIL %s\n' "${f#"$ROOT/"}"
    fail=1
  fi
done
exit "$fail"