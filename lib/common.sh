#!/usr/bin/env bash
# shellcheck disable=SC2034
# Shared helpers for the modded-ubuntu installer and CLI.

MODDED_SRC="${MODDED_SRC:-$(CDPATH='' cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)}"
MODDED_VERSION="$(cat "$MODDED_SRC/VERSION" 2>/dev/null || printf 'unknown')"

MODDED_HOME="${MODDED_HOME:-${XDG_DATA_HOME:-$HOME/.local/share}/modded-ubuntu}"
MODDED_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/modded-ubuntu"
MODDED_CONFIG="$MODDED_CONFIG_DIR/config"
MODDED_STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/modded-ubuntu"
MODDED_LOG="$MODDED_STATE_DIR/install.log"
MODDED_RUN_DIR="${TMPDIR:-/tmp}/modded-ubuntu"

CFG_CONTAINER="ubuntu"
CFG_MODE="source"
CFG_BASE_IMAGE=""
CFG_DISTRO="ubuntu:26.04"
CFG_MIRROR="http://azure.archive.ubuntu.com/ubuntu/"
CFG_USER=""
CFG_DESKTOP="xfce"
CFG_DISPLAY="x11"
CFG_GPU="off"
CFG_THEMES="1"
CFG_APPS="firefox,chromium"
CFG_SOURCE=""

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  R=$'\033[1;31m'; G=$'\033[1;32m'; Y=$'\033[1;33m'
  B=$'\033[1;34m'; C=$'\033[1;36m'; W=$'\033[1;37m'; N=$'\033[0m'
else
  R=''; G=''; Y=''; B=''; C=''; W=''; N=''
fi

log()  { printf '%s[modded]%s %s\n' "$C" "$N" "$*"; }
warn() { printf '%s[modded] warning:%s %s\n' "$Y" "$N" "$*" >&2; }
err()  { printf '%s[modded] error:%s %s\n' "$R" "$N" "$*" >&2; }
die()  { err "$*"; exit 1; }

debug() {
  [ "${MODDED_DEBUG:-0}" = 1 ] || return 0
  printf '%s[modded] debug:%s %s\n' "$B" "$N" "$*" >&2
}

have() { command -v "$1" >/dev/null 2>&1; }

need_cmd() { have "$1" || die "Missing required command: $1"; }

is_termux() {
  [ -n "${PREFIX:-}" ] && [ -d "${PREFIX:-}" ] && [ -d "${HOME:-}/../usr" ] 2>/dev/null ||     [ -d /data/data/com.termux/files/usr ]
}

require_termux() {
  is_termux || die "Run this inside Termux, not a desktop Linux shell."
}

ensure_dirs() {
  mkdir -p "$MODDED_HOME" "$MODDED_CONFIG_DIR" "$MODDED_STATE_DIR" "$MODDED_RUN_DIR"
}

config_load() {
  [ -f "$MODDED_CONFIG" ] || return 0
  # The config is written by this tool and contains simple KEY=value lines.
  # shellcheck disable=SC1090
  . "$MODDED_CONFIG"
}

config_get() {
  local key=$1 default=${2-}
  printf '%s' "${!key:-$default}"
}

config_save() {
  ensure_dirs
  {
    printf 'CFG_CONTAINER=%q\n' "$CFG_CONTAINER"
    printf 'CFG_MODE=%q\n' "$CFG_MODE"
    printf 'CFG_BASE_IMAGE=%q\n' "$CFG_BASE_IMAGE"
    printf 'CFG_DISTRO=%q\n' "$CFG_DISTRO"
    printf 'CFG_MIRROR=%q\n' "$CFG_MIRROR"
    printf 'CFG_USER=%q\n' "$CFG_USER"
    printf 'CFG_DESKTOP=%q\n' "$CFG_DESKTOP"
    printf 'CFG_DISPLAY=%q\n' "$CFG_DISPLAY"
    printf 'CFG_GPU=%q\n' "$CFG_GPU"
    printf 'CFG_THEMES=%q\n' "$CFG_THEMES"
    printf 'CFG_APPS=%q\n' "$CFG_APPS"
    printf 'CFG_SOURCE=%q\n' "$CFG_SOURCE"
  } >"$MODDED_CONFIG"
}

confirm() {
  local prompt=$1 default=${2:-no} answer
  if [ "${MODDED_YES:-0}" = 1 ]; then return 0; fi
  [ -t 0 ] || return 1
  if [ "$default" = yes ]; then prompt="$prompt [Y/n] "; else prompt="$prompt [y/N] "; fi
  printf '%s' "$prompt"
  read -r answer
  answer=${answer:-$default}
  case "$answer" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

version_ge() {
  [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n1)" = "$2" ]
}

validate_username() {
  local user=$1
  [[ "$user" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || return 1
  case "$user" in
    root|daemon|bin|sys|sync|games|man|lp|mail|news|uucp|proxy|www-data|backup|list|irc|gnats|nobody|ubuntu) return 1 ;;
  esac
  return 0
}

validate_display() {
  case "$1" in x11|vnc|both) return 0 ;; *) return 1 ;; esac
}

validate_gpu() {
  case "$1" in off|auto|virgl) return 0 ;; *) return 1 ;; esac
}

validate_desktop() {
  case "$1" in xfce|lxqt) return 0 ;; *) return 1 ;; esac
}

normalize_list() {
  printf '%s' "$1" | tr ',' '\n' |
    sed 's/^[[:space:]]*//; s/[[:space:]]*$//' |
    sed '/^$/d' | tr '\n' ',' | sed 's/,$//'
}

free_space_mb() {
  df -Pk "${1:-$HOME}" 2>/dev/null | awk 'NR==2 { print int($4 / 1024) }'
}

android_sdk() { getprop ro.build.version.sdk 2>/dev/null || printf '0'; }
android_release() { getprop ro.build.version.release 2>/dev/null || printf 'unknown'; }
device_abi() { getprop ro.product.cpu.abi 2>/dev/null || uname -m; }
device_model() { getprop ro.product.model 2>/dev/null || printf 'unknown'; }

random_password() {
  printf '%s' "$(date +%s%N)-$$-${RANDOM}" | sha256sum | cut -c1-16
}

notify() {
  local title=$1 body=${2-}
  if have termux-notification; then
    termux-notification --id modded-ubuntu --title "$title" --content "$body" --priority high >/dev/null 2>&1 || true
  fi
}

toast() {
  if have termux-toast; then termux-toast -g middle "$1" >/dev/null 2>&1 || true; fi
}

wake_lock() {
  if have termux-wake-lock; then termux-wake-lock >/dev/null 2>&1 || true; fi
}

run_logged() {
  local logfile=$1; shift
  "$@" 2>&1 | tee -a "$logfile"
  return "${PIPESTATUS[0]}"
}

termux_pkg_install() {
  local missing=() p
  for p in "$@"; do have "$p" || missing+=("$p"); done
  [ "${#missing[@]}" -eq 0 ] && return 0
  log "Installing Termux packages: ${missing[*]}"
  pkg install -y "${missing[@]}"
}

container_exists() {
  proot-distro list 2>/dev/null | awk -v name="$1" '$1 == name { found=1 } END { exit !found }'
}

require_container() {
  container_exists "$CFG_CONTAINER" || die "Container '$CFG_CONTAINER' is not installed. Run: modded install"
}

login_cmd() {
  local container=$1 user=$2; shift 2
  printf '%s\0' proot-distro login "$container" --user "$user" --shared-x11 --shared-tmp --redirect-ports -- "$@"
}

run_in_container() {
  local container=$1 user=$2; shift 2
  proot-distro login "$container" --user "$user" --shared-x11 --shared-tmp --redirect-ports -- "$@"
}

run_in_container_root() {
  local container=$1; shift
  proot-distro login "$container" --shared-x11 --shared-tmp --redirect-ports -- "$@"
}
