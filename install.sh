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
# shellcheck source=lib/menu.sh
. "$MODDED_SRC/lib/menu.sh"

install_main() {
  parse_install_args "$@" || exit 1

  if [ "$OPT_RESUME" = 1 ]; then
    config_load
    if [ "$OPT_MODE_SET" = 0 ]; then OPT_MODE="${CFG_MODE:-source}"; fi
    if [ "$OPT_APPS_SET" = 0 ]; then OPT_APPS="${CFG_APPS:-$OPT_APPS}"; fi
    if [ "$OPT_THEMES_SET" = 0 ]; then OPT_THEMES="${CFG_THEMES:-$OPT_THEMES}"; fi
    if [ "$OPT_DISPLAY_SET" = 0 ]; then OPT_DISPLAY="${CFG_DISPLAY:-$OPT_DISPLAY}"; fi
    if [ "$OPT_GPU_SET" = 0 ]; then OPT_GPU="${CFG_GPU:-$OPT_GPU}"; fi
    if [ "$OPT_VNC_GEOMETRY_SET" = 0 ]; then OPT_VNC_GEOMETRY="${CFG_VNC_GEOMETRY:-$OPT_VNC_GEOMETRY}"; fi
    if [ -z "$OPT_BASE_IMAGE" ]; then OPT_BASE_IMAGE="${CFG_BASE_IMAGE:-}"; fi
  fi

  if [ "$OPT_MODE" = base ]; then
    if [ -z "$OPT_BASE_IMAGE" ]; then
      OPT_BASE_IMAGE="$(cat "$MODDED_SRC/config/base-image" 2>/dev/null || true)"
    fi
    [ -n "$OPT_BASE_IMAGE" ] ||
      die "No base image configured. Pass --base-image or set config/base-image."
    OPT_DISTRO="$OPT_BASE_IMAGE"
  fi

  ensure_dirs
  touch "$MODDED_LOG"
  exec > >(tee -a "$MODDED_LOG") 2>&1
  preflight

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

  if [ "$OPT_YES" = 0 ] && [ "$OPT_MINIMAL" = 0 ] && [ "$OPT_APPS_SET" = 0 ] && [ -t 0 ]; then
    choose_options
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