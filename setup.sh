#!/usr/bin/env bash
set -Eeuo pipefail

DIR="$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
exec bash "$DIR/install.sh" "$@"