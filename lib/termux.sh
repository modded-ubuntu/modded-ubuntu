#!/usr/bin/env bash
# shellcheck disable=SC2034

MIN_FREE_MB=6000
MIN_FREE_MB_MINIMAL=3500

preflight() {
  require_termux
  local sdk arch free_mb min_free
  sdk="$(android_sdk)"
  arch="$(device_abi)"
  min_free="$MIN_FREE_MB"
  [ "${OPT_MINIMAL:-0}" = 1 ] && min_free="$MIN_FREE_MB_MINIMAL"

  if [ "$sdk" -lt 24 ] 2>/dev/null; then
    die "Android 7.0 (SDK 24) or newer is required. Found SDK $sdk."
  fi

  case "$arch" in
    arm64-v8a|aarch64|x86_64) ;;
    armeabi-v7a|armv7l|armv8l|arm) warn "32-bit device detected ($arch). Some apps and repositories will be unavailable." ;;
    *) warn "Unrecognised ABI: $arch. Continuing, but this is not a tested target." ;;
  esac

  free_mb="$(free_space_mb "$HOME")"
  if [ -n "$free_mb" ] && [ "$free_mb" -lt "$min_free" ]; then
    die "Need at least ${min_free} MB free in $HOME; found ${free_mb} MB."
  fi

  if ! have proot-distro; then
    log "proot-distro is not installed; it will be installed next."
  elif ! version_ge "$(proot_distro_version)" 5.0.0; then
    die "proot-distro 5.0 or newer is required. Run: pkg upgrade proot-distro"
  fi

  if [ "${OPT_DISPLAY:-x11}" != "vnc" ] && ! have termux-x11; then
    warn "Termux:X11 is selected but the termux-x11 package is missing; it will be installed."
  fi

  phantom_advice
  freezer_advice
}

proot_distro_version() {
  { proot-distro 2>&1 || true; } | awk -F"'" '/PRoot-Distro version/ { print $2; exit }'
}

phantom_advice() {
  local value sdk
  sdk="$(android_sdk)"
  [ "$sdk" -ge 31 ] 2>/dev/null || return 0
  value="$(settings get global settings_enable_monitor_phantom_procs 2>/dev/null || true)"
  case "$value" in
    null|1|'')
      warn "Android may kill a long-running desktop session (signal 9)."
      warn "Turn on Developer options -> Disable child process restrictions, or run:"
      warn "  adb shell settings put global settings_enable_monitor_phantom_procs false"
      ;;
  esac
}

freezer_advice() {
  local value
  value="$(settings get global cached_apps_freezer 2>/dev/null || true)"
  if [ "$value" = enabled ]; then
    warn "Android's cached-app freezer can make termux-api commands hang."
    warn "Disable it with: adb shell settings put global cached_apps_freezer disabled"
  fi
}

termux_pkg_install() {
  local missing=() p
  for p in "$@"; do have "$p" || missing+=("$p"); done
  [ "${#missing[@]}" -eq 0 ] && return 0
  log "Installing Termux packages: ${missing[*]}"
  pkg install -y "${missing[@]}"
}

ensure_termux_packages() {
  termux_pkg_install proot-distro pulseaudio curl
  if [ "${OPT_DISPLAY:-x11}" != "vnc" ]; then
    if [ ! -f "$PREFIX/etc/apt/sources.list.d/x11.list" ]; then
      pkg install -y x11-repo
    fi
    install_termux_x11
  fi
  if ! have termux-battery-status; then
    warn "Termux:API is not installed. Notifications and device checks will be limited."
  fi
}

install_termux_x11() {
  local api arch assets url deb
  api="https://api.github.com/repos/termux/termux-x11/releases/tags/nightly"
  arch="$(dpkg --print-architecture 2>/dev/null || uname -m)"
  assets="$(curl -fsSL "$api" 2>/dev/null | grep -o 'https://[^"]*termux-x11-nightly-[^"]*\.deb' || true)"
  url="$(printf '%s\n' "$assets" | grep -F -- "-${arch}.deb" | head -n1 || true)"
  if [ -z "$url" ]; then
    url="$(printf '%s\n' "$assets" | head -n1 || true)"
  fi

  if [ -n "$url" ]; then
    deb="$MODDED_TMP/termux-x11-nightly-${arch}.deb"
    log "Installing the Termux:X11 package for $arch."
    if curl -fL --retry 3 --retry-delay 2 -o "$deb" "$url"; then
      if apt install -y --allow-downgrades "$deb"; then
        rm -f "$deb"
        return 0
      fi
      warn "The downloaded Termux:X11 package did not install."
    else
      warn "Could not download the Termux:X11 package."
    fi
    rm -f "$deb"
  fi

  warn "Trying the Termux package instead."
  pkg install -y termux-x11-nightly
}
install_cli() {
  local src=${1:-$MODDED_SRC}
  ensure_dirs
  local dest="$MODDED_HOME/src"
  mkdir -p "$dest"
  if [ "$(CDPATH='' cd -- "$src" && pwd -P)" != "$(CDPATH='' cd -- "$dest" && pwd -P)" ]; then
    rm -rf "${dest:?}/lib" "${dest:?}/scripts" "${dest:?}/config" "${dest:?}/modded" "${dest:?}/VERSION" "${dest:?}/install.sh"
    cp -R "$src/lib" "$src/scripts" "$src/config" "$dest/"
    cp "$src/modded" "$src/install.sh" "$src/VERSION" "$dest/"
  fi
  if [ -n "${PREFIX:-}" ] && [ -x "$PREFIX/bin/bash" ]; then
    sed -i "1s|^#!.*|#!$PREFIX/bin/bash|" "$dest/modded"
  fi
  chmod +x "$dest/modded"
  ln -sfn "$dest/modded" "$PREFIX/bin/modded"
  ln -sfn "$dest/modded" "$PREFIX/bin/mu"
  cat >"$PREFIX/bin/ubuntu" <<EOF
#!$PREFIX/bin/sh
exec "$PREFIX/bin/modded" shell "\$@"
EOF
  chmod +x "$PREFIX/bin/ubuntu"
  termux-reload-settings >/dev/null 2>&1 || true
}

write_config() {
  CFG_CONTAINER="$OPT_CONTAINER"
  CFG_MODE="$OPT_MODE"
  CFG_BASE_IMAGE="$OPT_BASE_IMAGE"
  CFG_DISTRO="$OPT_DISTRO"
  CFG_MIRROR="$OPT_MIRROR"
  CFG_USER="$OPT_USER"
  CFG_DESKTOP="$OPT_DESKTOP"
  CFG_DISPLAY="$OPT_DISPLAY"
  CFG_VNC_GEOMETRY="$OPT_VNC_GEOMETRY"
  CFG_GPU="$OPT_GPU"
  CFG_THEMES="$OPT_THEMES"
  CFG_APPS="$OPT_APPS"
  CFG_SOURCE="$MODDED_SRC"
  config_save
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

