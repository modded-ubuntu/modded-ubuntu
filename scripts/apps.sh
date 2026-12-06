#!/usr/bin/env bash
set -Eeuo pipefail

APPS=${1:-}
[ -n "$APPS" ] || exit 0
DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)

warn() { printf 'warning: %s\n' "$*" >&2; }

for app in $(printf '%s' "$APPS" | tr ',' ' '); do
  case "$app" in
    firefox)
      bash "$DIR/firefox.sh" || warn "Firefox install failed"
      ;;
    chromium)
      bash "$DIR/chromium.sh" || warn "Chromium install failed"
      ;;
    vscode|code)
      bash "$DIR/vscode.sh" || warn "VS Code install failed"
      ;;
    sublime)
      bash "$DIR/sublime.sh" || warn "Sublime Text install failed"
      ;;
    vlc)
      apt-get install -y --no-install-recommends vlc || warn "VLC install failed"
      ;;
    mpv)
      apt-get install -y --no-install-recommends mpv || warn "MPV install failed"
      ;;
    *)
      warn "unknown app: $app"
      ;;
  esac
done

update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
update-mime-database /usr/share/mime >/dev/null 2>&1 || true