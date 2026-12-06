#!/usr/bin/env bash
# shellcheck disable=SC2034
# Pure functions so they can be unit tested.

install_usage() {
  cat <<'EOF'
Usage: bash install.sh [options]

Run it with no options for the guided setup. The installer asks for a
username, a password, and what to install.

  --user NAME          Ubuntu username (default: ubuntu)
  --password PASS      Ubuntu password (asked if omitted)
  --minimal            Desktop only: no extra apps, themes, or GPU
  --yes                Do not ask; use the defaults
  --resume             Continue an interrupted install
  --help               Show this help

Advanced
  --apps LIST          Apps to install, comma or space separated:
                       firefox, chromium, vscode, sublime, vlc, mpv
  --no-themes          Skip themes, fonts, icons, and wallpapers
  --mode MODE          source (default) or base (prebuilt image)
  --base-image REF     Image for --mode base
  --distro IMAGE       Image for --mode source (default: ubuntu:26.04)
  --container NAME     Container name (default: ubuntu)
  --mirror URL         Ubuntu mirror (default: azure.archive.ubuntu.com)
  --desktop DE         xfce (the supported desktop)
  --display MODE       x11, vnc, or both (default: x11)
  --vnc-geometry WxH   VNC screen size (default: 1440x720)
  --gpu MODE           off, auto, virgl, or on (default: off)
  --debug              Verbose output

With --yes, pass --password too unless the container already has the user.
EOF
}

parse_install_args() {
  OPT_USER=""
  OPT_PASSWORD=""
  OPT_MODE="source"
  OPT_MODE_SET=0
  OPT_BASE_IMAGE=""
  OPT_DISTRO="ubuntu:26.04"
  OPT_CONTAINER="ubuntu"
  OPT_MIRROR="http://azure.archive.ubuntu.com/ubuntu/"
  OPT_DESKTOP="xfce"
  OPT_DISPLAY="x11"
  OPT_DISPLAY_SET=0
  OPT_VNC_GEOMETRY="1440x720"
  OPT_VNC_GEOMETRY_SET=0
  OPT_GPU="off"
  OPT_GPU_SET=0
  OPT_APPS="firefox"
  OPT_APPS_SET=0
  OPT_THEMES=1
  OPT_THEMES_SET=0
  OPT_MINIMAL=0
  OPT_RESUME=0
  OPT_YES=0
  OPT_DEBUG=0

  while [ $# -gt 0 ]; do
    case "$1" in
      --user)     [ $# -ge 2 ] || { err "--user needs a value"; return 1; }; OPT_USER=$2; shift 2 ;;
      --password) [ $# -ge 2 ] || { err "--password needs a value"; return 1; }; OPT_PASSWORD=$2; shift 2 ;;
      --mode)     [ $# -ge 2 ] || { err "--mode needs a value"; return 1; }; OPT_MODE=$2; OPT_MODE_SET=1; shift 2 ;;
      --base-image) [ $# -ge 2 ] || { err "--base-image needs a value"; return 1; }; OPT_BASE_IMAGE=$2; shift 2 ;;
      --distro)   [ $# -ge 2 ] || { err "--distro needs a value"; return 1; }; OPT_DISTRO=$2; shift 2 ;;
      --container)[ $# -ge 2 ] || { err "--container needs a value"; return 1; }; OPT_CONTAINER=$2; shift 2 ;;
      --mirror)   [ $# -ge 2 ] || { err "--mirror needs a value"; return 1; }; OPT_MIRROR=$2; shift 2 ;;
      --desktop)  [ $# -ge 2 ] || { err "--desktop needs a value"; return 1; }; OPT_DESKTOP=$2; shift 2 ;;
      --display)  [ $# -ge 2 ] || { err "--display needs a value"; return 1; }; OPT_DISPLAY=$2; OPT_DISPLAY_SET=1; shift 2 ;;
      --vnc-geometry) [ $# -ge 2 ] || { err "--vnc-geometry needs a value"; return 1; }; OPT_VNC_GEOMETRY=$2; OPT_VNC_GEOMETRY_SET=1; shift 2 ;;
      --gpu)      [ $# -ge 2 ] || { err "--gpu needs a value"; return 1; }; OPT_GPU=$2; OPT_GPU_SET=1; shift 2 ;;
      --apps)     [ $# -ge 2 ] || { err "--apps needs a value"; return 1; }; OPT_APPS=$2; OPT_APPS_SET=1; shift 2 ;;
      --no-themes) OPT_THEMES=0; OPT_THEMES_SET=1; shift ;;
      --minimal)  OPT_MINIMAL=1; OPT_APPS=""; OPT_APPS_SET=1; OPT_THEMES=0; OPT_THEMES_SET=1; OPT_GPU="off"; shift ;;
      --resume)   OPT_RESUME=1; shift ;;
      --yes|-y)   OPT_YES=1; shift ;;
      --debug)    OPT_DEBUG=1; shift ;;
      --help|-h)  install_usage; exit 0 ;;
      *) err "Unknown option: $1"; install_usage >&2; return 1 ;;
    esac
  done

  case "$OPT_MODE" in
    source|base) ;;
    *) err "--mode must be source or base"; return 1 ;;
  esac
  validate_desktop "$OPT_DESKTOP" || { err "--desktop must be xfce"; return 1; }
  validate_display "$OPT_DISPLAY" || { err "--display must be x11, vnc, or both"; return 1; }
  validate_gpu "$OPT_GPU" || { err "--gpu must be off, auto, virgl, or on"; return 1; }
  if [ "$OPT_GPU" = on ]; then OPT_GPU=virgl; fi
  [[ "$OPT_VNC_GEOMETRY" =~ ^[0-9]+x[0-9]+$ ]] || { err "--vnc-geometry must look like 1440x720"; return 1; }
  [ -n "$OPT_CONTAINER" ] || { err "--container cannot be empty"; return 1; }
  [ -n "$OPT_DISTRO" ] || { err "--distro cannot be empty"; return 1; }
  [ -n "$OPT_MIRROR" ] || { err "--mirror cannot be empty"; return 1; }

  if [ -n "$OPT_USER" ]; then
    validate_username "$OPT_USER" || { err "Invalid username: $OPT_USER. Use lowercase letters, digits, underscores, or hyphens."; return 1; }
  fi
  if [ -n "$OPT_PASSWORD" ] && [[ "$OPT_PASSWORD" == *$'\n'* ]]; then
    err "Password cannot contain a newline"; return 1
  fi

  OPT_APPS="$(printf '%s' "$OPT_APPS" | tr ' ' ',')"
  OPT_APPS="$(normalize_list "$OPT_APPS")"
  return 0
}