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

welcome() {
  printf '\n%smodded-ubuntu %s%s\n' "$W" "$MODDED_VERSION" "$N"
  printf 'Ubuntu 26.04 with the XFCE desktop, inside Termux.\n\n'
  printf 'The first install takes 20 to 60 minutes and needs about 6 GB free.\n'
  printf 'You can stop with Ctrl-C. Run the installer again with --resume to continue.\n'
}

ask_install_user() {
  local answer
  if [ -n "$OPT_USER" ]; then
    return 0
  fi
  while :; do
    printf '\nUbuntu username [ubuntu]: '
    read -r answer || die "No input. For a non-interactive install, pass --user NAME."
    answer="${answer:-ubuntu}"
    if validate_username "$answer"; then
      OPT_USER="$answer"
      return 0
    fi
    printf 'Use 1 to 32 lowercase letters, digits, underscores, or hyphens, starting with a letter or underscore.\n'
  done
}

ask_install_password() {
  local first second
  if [ -n "$OPT_PASSWORD" ] || [ "$OPT_RESUME" = 1 ]; then
    return 0
  fi
  if [ "$OPT_YES" = 1 ] || [ ! -t 0 ]; then
    die "No password supplied. For a non-interactive install, pass --password 'your password'."
  fi
  printf '\nChoose a password for %s. Nothing shows while you type; that is normal.\n' "$OPT_USER"
  while :; do
    printf 'Password: '
    read -r -s first || die "No input. For a non-interactive install, pass --password."
    printf '\n'
    printf 'Repeat:   '
    read -r -s second || die "No input."
    printf '\n'
    if [ -z "$first" ]; then
      printf 'Password cannot be empty. Try again.\n'
      continue
    fi
    if [ "$first" != "$second" ]; then
      printf 'Passwords do not match. Try again.\n'
      continue
    fi
    OPT_PASSWORD="$first"
    return 0
  done
}

check_x11_app() {
  local answer
  if [ "${OPT_DISPLAY:-x11}" = vnc ]; then
    return 0
  fi
  if x11_app_installed; then
    return 0
  fi

  warn "The Termux:X11 app is not installed. The desktop cannot open without it."
  if [ -t 0 ] && [ "$OPT_YES" = 0 ]; then
    printf '\n  Open this page and install the universal APK:\n'
    printf '    %s\n\n' "$TERMUX_X11_URL"
    if have termux-open-url; then
      printf '  Opening the page now.\n'
      termux-open-url "$TERMUX_X11_URL" >/dev/null 2>&1 || true
    fi
    printf '  Press Enter when the app is installed, or type s to skip: '
    read -r answer || return 0
    case "${answer:-}" in
      s|S|skip)
        warn "Skipping the app. Install it later with: mu x11-apk"
        return 0
        ;;
    esac
    if x11_app_installed; then
      log "Termux:X11 app found."
      return 0
    fi
    warn "Still not found. Install it with: mu x11-apk, then start with: mu start"
    return 0
  fi
  printf '  Install it later with: mu x11-apk\n'
}

next_steps() {
  printf '\n%sUbuntu is ready.%s\n\n' "$G" "$N"
  if [ "${CFG_DISPLAY:-x11}" != vnc ] && ! x11_app_installed; then
    printf 'First install the Termux:X11 app, then start the desktop:\n'
    printf '  mu x11-apk\n'
    printf '  mu start\n\n'
  else
    printf 'Start the desktop:\n'
    printf '  mu start\n\n'
  fi
  printf 'Check it any time:\n'
  printf '  mu status\n'
  printf '  mu doctor\n\n'
  printf 'Add apps later:\n'
  printf '  mu apps\n'
  printf '  mu apps install firefox vlc\n\n'
  printf 'mu is short for modded-ubuntu. modded also works.\n\n'
}

on_install_error() {
  local rc=$?
  printf '\n'
  err "Install stopped (exit $rc)."
  printf '  Log: %s\n' "$MODDED_LOG"
  printf '  See what failed: mu logs\n'
  if [ -n "${OPT_USER:-}" ]; then
    printf '  Fix the cause, then resume: bash install.sh --resume --yes --user %s\n' "$OPT_USER"
  else
    printf '  Fix the cause, then resume: bash install.sh --resume --yes\n'
  fi
}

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
  trap on_install_error ERR

  if container_exists "$OPT_CONTAINER" &&
    container_configured "$OPT_CONTAINER" &&
    [ "$OPT_RESUME" = 0 ]; then
    config_load
    log "Ubuntu is already installed; refreshing the commands."
    install_cli
    next_steps
    return 0
  fi

  preflight

  welcome
  ask_install_user
  ask_install_password

  if [ "$OPT_YES" = 0 ] && [ "$OPT_MINIMAL" = 0 ] && [ "$OPT_APPS_SET" = 0 ] && [ -t 0 ]; then
    if ! choose_options; then
      log "Cancelled. Nothing was changed."
      exit 0
    fi
  fi

  wake_lock
  notify "modded-ubuntu" "Installing Ubuntu desktop. This can take 20-60 minutes."

  step "Installing Termux packages"
  ensure_termux_packages
  check_x11_app

  step "Installing Ubuntu. This can take 5 to 15 minutes."
  if container_exists "$OPT_CONTAINER"; then
    log "Container '$OPT_CONTAINER' already exists; resuming."
  else
    install_container
  fi

  step "Setting up the desktop. This can take 15 to 45 minutes."
  bootstrap_container

  step "Installing the commands"
  install_cli
  write_config

  notify "modded-ubuntu" "Install finished. Run: mu start"
  next_steps
}

install_main "$@"