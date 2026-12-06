#!/usr/bin/env bash
# shellcheck disable=SC2034

main() {
  local cmd=${1:-help}
  [ $# -gt 0 ] && shift || true
  case "$cmd" in
    install)  exec bash "$MODDED_SRC/install.sh" "$@" ;;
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
    version)  printf 'modded-ubuntu %s\n' "$MODDED_VERSION" ;;
    help|-h|--help) usage ;;
    *) err "Unknown command: $cmd"; usage >&2; exit 1 ;;
  esac
}

usage() {
  printf 'modded-ubuntu %s\n\n' "$MODDED_VERSION"
  cat <<'EOF'
Usage: mu <command> [options]

modded is an alias for mu.

  install     Install or resume the Ubuntu desktop
  start       Start the display and desktop session
  stop        Stop the desktop session
  restart     Stop, then start
  status      Show container, display, audio, and GPU state
  shell       Open a shell in the Ubuntu container
  doctor      Diagnose the phone and the container
  update      Pull the latest scripts and re-apply them
  backup      Archive the container
  restore     Restore a container archive
  reset       Reinstall the container from scratch
  remove      Delete the container and installed files
  gpu         Show or change GPU acceleration
  apps        Install optional applications
  themes      Install fonts, icons, wallpapers, and GTK themes
  mic         Turn the microphone source on or off
  x11-apk     Open the Termux:X11 nightly download page
  logs        Show the installer log (--copy to copy it)
  version     Print the version

Run "modded install --help" for install options.
EOF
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
  [ -n "$CFG_USER" ] || die "No user configured. Run: modded install"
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
  local yes=0
  [ "${1:-}" = "--yes" ] && { yes=1; shift; }
  [ "$yes" = 1 ] && MODDED_YES=1
  restore_container "$@"
}

cmd_reset() {
  config_load
  local yes=0
  [ "${1:-}" = "--yes" ] && { yes=1; shift; }
  [ "$yes" = 1 ] && MODDED_YES=1
  reset_container "$@"
}

cmd_remove() {
  config_load
  local yes=0
  [ "${1:-}" = "--yes" ] && { yes=1; shift; }
  [ "$yes" = 1 ] && MODDED_YES=1
  remove_all "$@"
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
  local url="https://github.com/termux/termux-x11/releases/tag/nightly"
  if have termux-open-url; then
    termux-open-url "$url"
  else
    printf '%s\n' "$url"
  fi
}

cmd_logs() {
  if [ "${1:-}" = "--copy" ]; then
    [ -f "$MODDED_LOG" ] || die "No installer log at $MODDED_LOG"
    have termux-clipboard-set || die "termux-clipboard-set is not available"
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