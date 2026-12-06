#!/usr/bin/env bash
# proot-distro lifecycle and in-container bootstrap.

container_exists() {
  local name=$1
  proot-distro list -q 2>/dev/null | grep -qx "$name"
}

require_container() {
  container_exists "$CFG_CONTAINER" || die "Container '$CFG_CONTAINER' is not installed. Run: modded install"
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
  log "Configuring the desktop inside '$OPT_CONTAINER'. This is the long step."
  proot-distro login "$OPT_CONTAINER" \
    --bind "$MODDED_SRC:/root/modded-ubuntu" \
    --bind "$MODDED_RUN_DIR:/run/modded-ubuntu" \
    -- /bin/bash /root/modded-ubuntu/scripts/bootstrap.sh
}

bootstrap_resume() {
  local upgrade=${1:-0}
  local src="$MODDED_HOME/src"
  [ -x "$src/scripts/bootstrap.sh" ] || src="${CFG_SOURCE:-$MODDED_SRC}"
  [ -x "$src/scripts/bootstrap.sh" ] || die "Cannot find scripts in $src"
  ensure_mountpoints "$CFG_CONTAINER"
  write_bootstrap_env "$CFG_USER" "" "$CFG_DESKTOP" "$CFG_DISPLAY" "$CFG_APPS" "$CFG_THEMES" 1 "$upgrade" "${CFG_MIRROR:-http://azure.archive.ubuntu.com/ubuntu/}" "${CFG_MODE:-source}"
  proot-distro login "$CFG_CONTAINER" \
    --bind "$src:/root/modded-ubuntu" \
    --bind "$MODDED_RUN_DIR:/run/modded-ubuntu" \
    -- /bin/bash /root/modded-ubuntu/scripts/bootstrap.sh
}

update_all() {
  local src="${CFG_SOURCE:-$MODDED_SRC}"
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
  local out=${1:-"$HOME/modded-ubuntu-$(date +%Y%m%d-%H%M%S).tar.xz"}
  mkdir -p "$(dirname "$out")"
  log "Backing up '$CFG_CONTAINER' to $out"
  proot-distro backup "$CFG_CONTAINER" --output "$out"
  printf '%s\n' "$out"
}

restore_container() {
  local file=${1:-}
  [ -n "$file" ] || die "Usage: modded restore FILE"
  [ -f "$file" ] || die "No such backup: $file"
  confirm "Restore $file? This replaces the current '$CFG_CONTAINER' container." no ||
    die "Cancelled."
  proot-distro restore "$file"
  notify "modded-ubuntu" "Container restored."
}

reset_container() {
  confirm "Reset '$CFG_CONTAINER'? All files inside Ubuntu will be lost." no ||
    die "Cancelled."
  proot-distro reset "$CFG_CONTAINER"
  bootstrap_resume 0
  notify "modded-ubuntu" "Container reset."
}

remove_all() {
  local purge=0
  [ "${1:-}" = "--purge" ] && purge=1
  confirm "Delete '$CFG_CONTAINER'? All files inside Ubuntu will be lost." no ||
    die "Cancelled."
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

apps_command() {
  local action=${1:-install}
  shift || true
  case "$action" in
    install)
      local apps
      apps="$(normalize_list "$*")"
      [ -n "$apps" ] || die "Usage: modded apps install firefox,chromium,..."
      local src="$MODDED_HOME/src"
      [ -x "$src/scripts/apps.sh" ] || src="${CFG_SOURCE:-$MODDED_SRC}"
      proot-distro login "$CFG_CONTAINER" \
        --bind "$src:/root/modded-ubuntu" \
        -- /bin/bash /root/modded-ubuntu/scripts/apps.sh "$apps"
      ;;
    list)
      printf 'firefox chromium vscode sublime vlc mpv\n'
      ;;
    *)
      die "Usage: modded apps [install|list] ..."
      ;;
  esac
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
    *) die "Usage: modded gpu [on|auto|off|status]" ;;
  esac
}