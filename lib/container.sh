#!/usr/bin/env bash
# proot-distro lifecycle and in-container bootstrap.

container_exists() {
  local name=$1
  proot-distro list -q 2>/dev/null | grep -qx "$name"
}

require_container() {
  container_exists "$CFG_CONTAINER" || die "Container '$CFG_CONTAINER' is not installed. Run: mu install"
}

container_configured() {
  local name=$1
  proot-distro login "$name" -- test -f /var/lib/modded-ubuntu/installed-at >/dev/null 2>&1
}

install_container() {
  log "Installing $OPT_DISTRO as '$OPT_CONTAINER'..."
  proot-distro install -n "$OPT_CONTAINER" "$OPT_DISTRO"
}

ensure_mountpoints() {
  local container=$1
  proot-distro login "$container" -- mkdir -p /root/modded-ubuntu /run/modded-ubuntu >/dev/null 2>&1 || true
}

write_bootstrap_env() {
  local user=$1 password=$2 desktop=$3 display=$4 apps=$5 themes=$6 resume=$7 upgrade=$8 mirror=$9 mode=${10}
  ensure_dirs
  umask 077
  {
    printf 'MODDED_USER=%q\n' "$user"
    printf 'MODDED_PASSWORD=%q\n' "$password"
    printf 'MODDED_DESKTOP=%q\n' "$desktop"
    printf 'MODDED_DISPLAY=%q\n' "$display"
    printf 'MODDED_APPS=%q\n' "$apps"
    printf 'MODDED_THEMES=%q\n' "$themes"
    printf 'MODDED_RESUME=%q\n' "$resume"
    printf 'MODDED_UPGRADE=%q\n' "$upgrade"
    printf 'MODDED_APT_MIRROR=%q\n' "$mirror"
    printf 'MODDED_MODE=%q\n' "$mode"
    printf 'MODDED_TERMUX_OPEN=%q\n' "${PREFIX:-/data/data/com.termux/files/usr}/bin/termux-open"
  } >"$MODDED_RUN_DIR/bootstrap.env"
  chmod 600 "$MODDED_RUN_DIR/bootstrap.env"
}

bootstrap_container() {
  ensure_mountpoints "$OPT_CONTAINER"
  write_bootstrap_env "$OPT_USER" "$OPT_PASSWORD" "$OPT_DESKTOP" "$OPT_DISPLAY" "$OPT_APPS" "$OPT_THEMES" "$OPT_RESUME" 0 "$OPT_MIRROR" "$OPT_MODE"
  log "Configuring the desktop inside '$OPT_CONTAINER'."
  if ! proot-distro login "$OPT_CONTAINER" \
    --bind "$MODDED_SRC:/root/modded-ubuntu" \
    --bind "$MODDED_RUN_DIR:/run/modded-ubuntu" \
    -- /bin/bash /root/modded-ubuntu/scripts/bootstrap.sh; then
    rm -f "$MODDED_RUN_DIR/bootstrap.env"
    return 1
  fi
  rm -f "$MODDED_RUN_DIR/bootstrap.env"
}

bootstrap_resume() {
  local upgrade=${1:-0}
  local src="$MODDED_HOME/src"
  [ -x "$src/scripts/bootstrap.sh" ] || src="${CFG_SOURCE:-$MODDED_SRC}"
  [ -x "$src/scripts/bootstrap.sh" ] || die "Cannot find scripts in $src"
  ensure_mountpoints "$CFG_CONTAINER"
  write_bootstrap_env "$CFG_USER" "" "$CFG_DESKTOP" "$CFG_DISPLAY" "$CFG_APPS" "$CFG_THEMES" 1 "$upgrade" "${CFG_MIRROR:-http://azure.archive.ubuntu.com/ubuntu/}" "${CFG_MODE:-source}"
  if ! proot-distro login "$CFG_CONTAINER" \
    --bind "$src:/root/modded-ubuntu" \
    --bind "$MODDED_RUN_DIR:/run/modded-ubuntu" \
    -- /bin/bash /root/modded-ubuntu/scripts/bootstrap.sh; then
    rm -f "$MODDED_RUN_DIR/bootstrap.env"
    return 1
  fi
  rm -f "$MODDED_RUN_DIR/bootstrap.env"
}

update_all() {
  local src="${CFG_SOURCE:-$MODDED_SRC}"
  if [ ! -d "$src" ]; then src="$MODDED_SRC"; fi
  if [ -d "$src/.git" ]; then
    log "Updating $src..."
    if ! git -C "$src" pull --ff-only; then
      warn "git pull failed; keeping the installed copy."
    fi
  else
    warn "$src is not a git checkout; skipping source update."
  fi
  install_cli "$src"
  bootstrap_resume 1
  notify "modded-ubuntu" "Update finished."
}

backup_container() {
  require_container
  local out=${1:-"$HOME/modded-ubuntu-$(date +%Y%m%d-%H%M%S).tar.xz"}
  mkdir -p "$(dirname "$out")"
  log "Backing up '$CFG_CONTAINER' to $out"
  proot-distro backup "$CFG_CONTAINER" --output "$out"
  log "Backup saved to $out"
  printf '%s\n' "$out"
}

restore_container() {
  local file=${1:-}
  [ -n "$file" ] || die "Usage: mu restore FILE"
  [ -f "$file" ] || die "No such backup: $file"
  confirm "Restore $file? This replaces the '$CFG_CONTAINER' container. Files inside Ubuntu that are not in the backup will be lost." no ||
    die "Cancelled. Nothing was changed."
  proot-distro restore "$file"
  notify "modded-ubuntu" "Container restored."
}

reset_container() {
  require_container
  confirm "Reset '$CFG_CONTAINER'? Everything inside Ubuntu will be lost. Back up first with: mu backup" no ||
    die "Cancelled. Nothing was changed."
  proot-distro reset "$CFG_CONTAINER"
  bootstrap_resume 0
  notify "modded-ubuntu" "Container reset."
}

remove_all() {
  local purge=0
  if [ "${1:-}" = "--purge" ]; then purge=1; fi
  local message="Delete '$CFG_CONTAINER' and the mu command? Everything inside Ubuntu will be lost."
  if [ "$purge" = 1 ]; then message="$message The saved settings and logs will also be deleted."; fi
  confirm "$message" no || die "Cancelled. Nothing was changed."
  stop_desktop --all >/dev/null 2>&1 || true
  rm -f "$HOME/.sound"
  if container_exists "$CFG_CONTAINER"; then
    proot-distro remove "$CFG_CONTAINER"
  fi
  rm -f "$PREFIX/bin/modded" "$PREFIX/bin/mu" "$PREFIX/bin/ubuntu"
  if [ "$purge" = 1 ]; then
    rm -rf "$MODDED_HOME" "$MODDED_CONFIG_DIR" "$MODDED_STATE_DIR" "$MODDED_RUN_DIR"
  fi
  log "Removed."
}

APP_NAMES=" firefox chromium vscode sublime vlc mpv "

app_supported() {
  case "$APP_NAMES" in
    *" $1 "*) return 0 ;;
    *) return 1 ;;
  esac
}

apps_list() {
  printf 'Apps you can install\n\n'
  printf '  firefox    Web browser\n'
  printf '  chromium   Web browser\n'
  printf '  vscode     Code editor (VS Code)\n'
  printf '  sublime    Code editor (Sublime Text)\n'
  printf '  vlc        Media player\n'
  printf '  mpv        Media player\n'
  printf '\nInstall one or more:\n'
  printf '  mu apps install firefox vlc\n'
}

apps_command() {
  local action=${1:-list}
  case "$action" in
    list|""|--help|-h)
      apps_list
      return 0
      ;;
    install)
      shift
      ;;
    *)
      # "mu apps firefox" means "mu apps install firefox".
      ;;
  esac

  local IFS=', '
  local -a words=() wanted=()
  local raw existing seen
  read -ra words <<< "$*"

  for raw in "${words[@]}"; do
    [ -n "$raw" ] || continue
    if [ "$raw" = code ]; then raw=vscode; fi
    app_supported "$raw" || die "Unknown app: $raw. Run: mu apps to see the list."
    seen=0
    for existing in "${wanted[@]}"; do
      if [ "$existing" = "$raw" ]; then seen=1; fi
    done
    if [ "$seen" = 0 ]; then wanted+=("$raw"); fi
  done

  [ "${#wanted[@]}" -gt 0 ] ||
    die "Name at least one app. Example: mu apps install firefox vlc"

  local apps src
  apps="$(IFS=,; printf '%s' "${wanted[*]}")"
  src="$MODDED_HOME/src"
  [ -x "$src/scripts/apps.sh" ] || src="${CFG_SOURCE:-$MODDED_SRC}"
  log "Installing: ${wanted[*]}"
  require_container
  proot-distro login "$CFG_CONTAINER" \
    --bind "$src:/root/modded-ubuntu" \
    -- /bin/bash /root/modded-ubuntu/scripts/apps.sh "$apps"
}

themes_command() {
  local src="$MODDED_HOME/src"
  [ -x "$src/scripts/themes.sh" ] || src="${CFG_SOURCE:-$MODDED_SRC}"
  [ -x "$src/scripts/themes.sh" ] || die "Cannot find themes.sh in $src"
  proot-distro login "$CFG_CONTAINER" \
    --bind "$src:/root/modded-ubuntu" \
    -- /bin/bash /root/modded-ubuntu/scripts/themes.sh "$CFG_USER"
}

gpu_command() {
  case "${1:-status}" in
    on|virgl) CFG_GPU=virgl; config_save; log "GPU set to virgl. Restart the desktop." ;;
    auto)     CFG_GPU=auto; config_save; log "GPU set to auto. Restart the desktop." ;;
    off)      CFG_GPU=off; config_save; log "GPU disabled. Restart the desktop." ;;
    status)   printf 'GPU: %s\n' "$CFG_GPU" ;;
    *) die "Usage: mu gpu [on|auto|off|status]" ;;
  esac
}