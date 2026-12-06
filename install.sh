#!/usr/bin/env bash
set -Eeuo pipefail

MODDED_SRC="$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
export MODDED_SRC

# shellcheck source=lib/common.sh
. "$MODDED_SRC/lib/common.sh"
# shellcheck source=lib/args.sh
. "$MODDED_SRC/lib/args.sh"
# shellcheck source=lib/termux.sh
. "$MODDED_SRC/lib/termux.sh"
# shellcheck source=lib/container.sh
. "$MODDED_SRC/lib/container.sh"

install_main() {
  parse_install_args "$@" || exit 1
  preflight
  ensure_dirs

  if container_exists "$OPT_CONTAINER" &&
    container_configured "$OPT_CONTAINER" &&
    [ "$OPT_RESUME" = 0 ]; then
    log "Already installed; refreshing the CLI only."
    install_cli
    next_steps
    return 0
  fi

  if [ "$OPT_YES" = 0 ] && [ -z "$OPT_USER" ]; then
    install_usage
    printf '\nUsername: '
    read -r OPT_USER
  fi
  if [ -z "$OPT_USER" ]; then
    OPT_USER=ubuntu
  fi
  validate_username "$OPT_USER" || die "Invalid username: $OPT_USER"

  if [ -z "$OPT_PASSWORD" ] && [ "$OPT_RESUME" = 0 ]; then
    if [ -t 0 ] && [ "$OPT_YES" = 0 ]; then
      printf 'Password for %s: ' "$OPT_USER"
      read -r -s OPT_PASSWORD
      printf '\n'
    else
      OPT_PASSWORD="$(random_password)"
      warn "No password supplied; generated one: $OPT_PASSWORD"
      warn "Change it with: modded shell && passwd"
    fi
  fi

  wake_lock
  notify "modded-ubuntu" "Installing Ubuntu desktop. This can take 20-60 minutes."

  ensure_termux_packages

  if container_exists "$OPT_CONTAINER"; then
    log "Container '$OPT_CONTAINER' already exists; resuming."
  else
    install_container
  fi

  bootstrap_container
  install_cli
  write_config

  notify "modded-ubuntu" "Install finished. Run: modded start"
  next_steps
}

install_main "$@"