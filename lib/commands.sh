#!/usr/bin/env bash
# shellcheck disable=SC2034

main() {
  local cmd=${1:-help}
  [ $# -gt 0 ] && shift || true
  case "$cmd" in
    install)  cmd_install "$@" ;;
    start)    cmd_start "$@" ;;
    stop)     cmd_stop "$@" ;;
    restart)  cmd_stop "$@"; cmd_start "$@" ;;
    status)   cmd_status "$@" ;;
    shell)    cmd_shell "$@" ;;
    doctor)   cmd_doctor "$@" ;;
    update)   cmd_update "$@" ;;
    backup)   cmd_backup "$@" ;;
    restore)  cmd_restore "$@" ;;
    reset)    cmd_reset "$@" ;;
    remove)   cmd_remove "$@" ;;
    gpu)      cmd_gpu "$@" ;;
    apps)     cmd_apps "$@" ;;
    themes)   cmd_themes "$@" ;;
    mic)      cmd_mic "$@" ;;
    x11-apk)  cmd_x11_apk "$@" ;;
    logs)     cmd_logs "$@" ;;
    version|--version|-v) printf 'modded-ubuntu %s\n' "$MODDED_VERSION" ;;
    help|-h|--help) usage ;;
    *) err "Unknown command: $cmd"; printf '\n' >&2; usage >&2; exit 1 ;;
  esac
}

usage() {
  printf 'modded-ubuntu %s\n\n' "$MODDED_VERSION"
  cat <<'EOF'
Usage: mu <command> [options]

Everyday
  mu install          Install the desktop, or finish an interrupted install
  mu start            Start the desktop
  mu stop             Stop the desktop
  mu restart          Stop, then start
  mu status           Show what is running
  mu doctor           Check the phone and the desktop, with fixes
  mu shell            Open the Ubuntu shell
  mu apps             List apps you can add
  mu apps install firefox vlc
  mu themes           Add themes, fonts, icons, and wallpapers
  mu mic on|off       Turn the microphone on or off

Keep and repair
  mu backup [file]    Save the container to a file
  mu restore FILE     Replace the container from a backup
  mu reset            Reinstall the container from scratch
  mu remove           Delete the container and the commands
  mu update           Update the commands and the desktop
  mu gpu              Show or change GPU acceleration
  mu logs             Show the install log, or --copy to copy it

Display
  mu x11-apk          Open the Termux:X11 app download page

modded is an alias for mu.
Run "mu install --help" for install options.
EOF
}

cmd_install() {
  [ -f "$MODDED_SRC/install.sh" ] ||
    die "The installer script is missing. Clone the repo again and run bash install.sh."
  exec bash "$MODDED_SRC/install.sh" "$@"
}

cmd_start() {
  config_load
  require_container
  start_desktop "$@"
}

cmd_stop() {
  config_load
  stop_desktop "$@"
}

cmd_status() {
  config_load
  status_desktop
}

cmd_shell() {
  config_load
  require_container
  [ -n "$CFG_USER" ] || die "No user configured. Run: mu install"
  exec proot-distro login "$CFG_CONTAINER" --user "$CFG_USER" --shared-tmp --redirect-ports -- "${SHELL:-/bin/bash}" -l
}

cmd_doctor() {
  config_load
  doctor_all "$@"
}

cmd_update() {
  config_load
  update_all "$@"
}

cmd_backup() {
  config_load
  backup_container "$@"
}

cmd_restore() {
  config_load
  local file=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --yes|-y) MODDED_YES=1 ;;
      -*) die "Unknown restore option: $1" ;;
      *) file=$1 ;;
    esac
    shift
  done
  [ -n "$file" ] || die "Usage: mu restore FILE [--yes]"
  restore_container "$file"
}

cmd_reset() {
  config_load
  while [ $# -gt 0 ]; do
    case "$1" in
      --yes|-y) MODDED_YES=1 ;;
      *) die "Unknown reset option: $1" ;;
    esac
    shift
  done
  reset_container
}

cmd_remove() {
  config_load
  local purge=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --yes|-y) MODDED_YES=1 ;;
      --purge) purge=1 ;;
      *) die "Unknown remove option: $1" ;;
    esac
    shift
  done
  if [ "$purge" = 1 ]; then
    remove_all --purge
  else
    remove_all
  fi
}

cmd_gpu() {
  config_load
  gpu_command "$@"
}

cmd_apps() {
  config_load
  apps_command "$@"
}

cmd_themes() {
  config_load
  require_container
  themes_command "$@"
}

cmd_mic() {
  mic_command "$@"
}

cmd_x11_apk() {
  log "Opening the Termux:X11 download page."
  if have termux-open-url && termux-open-url "$TERMUX_X11_URL" >/dev/null 2>&1; then
    log "Opened in your browser."
    return 0
  fi
  printf '\nOpen this page and install the universal APK:\n'
  printf '  %s\n\n' "$TERMUX_X11_URL"
}

cmd_logs() {
  if [ "${1:-}" = "--copy" ]; then
    [ -f "$MODDED_LOG" ] || die "No installer log at $MODDED_LOG"
    have termux-clipboard-set || die "termux-clipboard-set is not available. Install Termux:API."
    tail -n 200 "$MODDED_LOG" | termux-clipboard-set
    log "Copied the last 200 log lines to the clipboard."
    return
  fi
  if [ -f "$MODDED_LOG" ]; then
    tail -n "${1:-120}" "$MODDED_LOG"
  else
    warn "No installer log at $MODDED_LOG"
  fi
}