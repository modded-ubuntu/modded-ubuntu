#!/usr/bin/env bash

choose_options() {
  local browser ide media themes
  local -a apps=()

  cat <<'EOF'

Choose what to install. Press Enter for the default.

  Browser
    1) Firefox (default)
    2) Chromium
    3) Both
    4) None
EOF
  read -r -p '  Browser [1-4]: ' browser
  case "${browser:-1}" in
    1) apps+=(firefox) ;;
    2) apps+=(chromium) ;;
    3) apps+=(firefox chromium) ;;
    *) ;;
  esac

  if [ "$(device_abi)" != "armeabi-v7a" ] && [ "$(device_abi)" != "armv7l" ]; then
    cat <<'EOF'

  IDE
    1) Sublime Text
    2) VS Code
    3) Both
    4) None (default)
EOF
    read -r -p '  IDE [1-4]: ' ide
    case "${ide:-4}" in
      1) apps+=(sublime) ;;
      2) apps+=(vscode) ;;
      3) apps+=(sublime vscode) ;;
      *) ;;
    esac
  fi

  cat <<'EOF'

  Media player
    1) VLC
    2) MPV
    3) Both
    4) None (default)
EOF
  read -r -p '  Media player [1-4]: ' media
  case "${media:-4}" in
    1) apps+=(vlc) ;;
    2) apps+=(mpv) ;;
    3) apps+=(vlc mpv) ;;
    *) ;;
  esac

  if [ "${OPT_THEMES_SET:-0}" = 0 ]; then
    read -r -p '  Install fonts, icons, wallpapers, and GTK themes? [Y/n]: ' themes
    case "${themes:-y}" in
      y|Y|yes|YES) OPT_THEMES=1 ;;
      *) OPT_THEMES=0 ;;
    esac
  fi

  OPT_APPS="$(IFS=,; printf '%s' "${apps[*]}")"
  echo
  echo "  Selected apps: ${OPT_APPS:-none}"
  echo "  Themes: $([ "$OPT_THEMES" = 1 ] && echo yes || echo no)"
  echo "  Audio output starts automatically with the desktop. Microphone: modded mic on"
  echo
}