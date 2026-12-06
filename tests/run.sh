#!/usr/bin/env bash
set -u

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
fail=0

for test_file in "$ROOT"/tests/unit/*_test.sh; do
  [ -f "$test_file" ] || continue
  printf '== %s ==\n' "$(basename "$test_file")"
  if ! bash "$test_file"; then
    fail=1
  fi
done

if [ "$fail" -ne 0 ]; then
  printf 'FAILED\n' >&2
  exit 1
fi
printf 'All tests passed.\n'
