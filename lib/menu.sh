#!/usr/bin/env bash

menu_ask_browser() {
  local answer
  while :; do
    printf '\n  Browser\n'
    printf '    1  Firefox (default)\n'
    printf '    2  Chromium\n'
    printf '    3  Firefox and Chromium\n'
    printf '    4  None\n'
    printf '  Choice [1]: '
    read -r answer || return 1
    case "${answer:-1}" in
      1|firefox|f)     MENU_BROWSER="firefox"; return 0 ;;
      2|chromium|c)    MENU_BROWSER="chromium"; return 0 ;;
      3|both|b)        MENU_BROWSER="firefox chromium"; return 0 ;;
      4|none|n)        MENU_BROWSER=""; return 0 ;;
      q|Q|quit|cancel) return 2 ;;
      *) printf '  Enter 1, 2, 3, or 4. Press Enter for Firefox.\n' ;;
    esac
  done
}

menu_ask_ide() {
  local answer arch
  arch="$(device_abi)"
  case "$arch" in
    armeabi-v7a|armv7l|armv8l|arm)
      MENU_IDE=""
      printf '\n  Code editor: not offered on 32-bit devices.\n'
      return 0
      ;;
  esac

  while :; do
    printf '\n  Code editor\n'
    printf '    1  Sublime Text\n'
    printf '    2  VS Code\n'
    printf '    3  Both\n'
    printf '    4  None (default)\n'
    printf '  Choice [4]: '
    read -r answer || return 1
    case "${answer:-4}" in
      1|sublime)       MENU_IDE="sublime"; return 0 ;;
      2|vscode|code)   MENU_IDE="vscode"; return 0 ;;
      3|both|b)        MENU_IDE="sublime vscode"; return 0 ;;
      4|none|n)        MENU_IDE=""; return 0 ;;
      q|Q|quit|cancel) return 2 ;;
      *) printf '  Enter 1, 2, 3, or 4. Press Enter for none.\n' ;;
    esac
  done
}

menu_ask_media() {
  local answer
  while :; do
    printf '\n  Media player\n'
    printf '    1  VLC\n'
    printf '    2  MPV\n'
    printf '    3  Both\n'
    printf '    4  None (default)\n'
    printf '  Choice [4]: '
    read -r answer || return 1
    case "${answer:-4}" in
      1|vlc)           MENU_MEDIA="vlc"; return 0 ;;
      2|mpv)           MENU_MEDIA="mpv"; return 0 ;;
      3|both|b)        MENU_MEDIA="vlc mpv"; return 0 ;;
      4|none|n)        MENU_MEDIA=""; return 0 ;;
      q|Q|quit|cancel) return 2 ;;
      *) printf '  Enter 1, 2, 3, or 4. Press Enter for none.\n' ;;
    esac
  done
}

menu_ask_display() {
  local answer
  if [ "${OPT_DISPLAY_SET:-0}" = 1 ]; then
    return 0
  fi
  while :; do
    printf '\n  Display\n'
    printf '    1  On this phone, in Termux:X11 (default)\n'
    printf '    2  On another device, with VNC\n'
    printf '    3  Both\n'
    printf '  Choice [1]: '
    read -r answer || return 1
    case "${answer:-1}" in
      1|phone|x11)     OPT_DISPLAY=x11; OPT_DISPLAY_SET=1; return 0 ;;
      2|remote|vnc)    OPT_DISPLAY=vnc; OPT_DISPLAY_SET=1; return 0 ;;
      3|both|b)        OPT_DISPLAY=both; OPT_DISPLAY_SET=1; return 0 ;;
      q|Q|quit|cancel) return 2 ;;
      *) printf '  Enter 1, 2, or 3. Press Enter for this phone.\n' ;;
    esac
  done
}

menu_ask_gpu() {
  local answer
  if [ "${OPT_GPU_SET:-0}" = 1 ]; then
    return 0
  fi
  while :; do
    printf '\n  GPU acceleration\n'
    printf '    1  Off (default, works everywhere)\n'
    printf '    2  Auto (only if virglrenderer-android is installed)\n'
    printf '    3  On (try virgl; it can make the desktop unstable)\n'
    printf '  Choice [1]: '
    read -r answer || return 1
    case "${answer:-1}" in
      1|off)           OPT_GPU=off; OPT_GPU_SET=1; return 0 ;;
      2|auto)          OPT_GPU=auto; OPT_GPU_SET=1; return 0 ;;
      3|on|virgl)      OPT_GPU=virgl; OPT_GPU_SET=1; return 0 ;;
      q|Q|quit|cancel) return 2 ;;
      *) printf '  Enter 1, 2, or 3. Press Enter for off.\n' ;;
    esac
  done
}

menu_summary() {
  local answer apps display gpu
  apps="$(printf '%s' "${OPT_APPS:-}" | tr ',' ' ')"
  case "${OPT_DISPLAY:-x11}" in
    vnc) display="remote, with VNC" ;;
    both) display="this phone and VNC" ;;
    *) display="this phone, in Termux:X11" ;;
  esac
  gpu="${OPT_GPU:-off}"
  printf '\n  Summary\n'
  printf '    Apps      %s\n' "${apps:-none}"
  printf '    Display   %s\n' "$display"
  printf '    GPU       %s\n' "$gpu"
  printf '    Themes    %s\n' "$([ "${OPT_THEMES:-1}" = 1 ] && printf yes || printf no)"
  printf '    Audio     automatic\n'
  printf '    Microphone off, turn on later with: mu mic on\n'
  printf '\n  Press Enter to install, or type q to cancel: '
  read -r answer || return 1
  case "${answer:-}" in
    q|Q|quit|cancel) return 2 ;;
  esac
}

menu_ask_themes() {
  local answer
  if [ "${OPT_THEMES_SET:-0}" = 1 ]; then
    return 0
  fi
  while :; do
    printf '\n  Themes and wallpapers\n'
    printf '    Adds fonts, icons, a wallpaper, and a GTK theme.\n'
    printf '  Install them? [Y/n]: '
    read -r answer || return 1
    case "${answer:-y}" in
      y|Y|yes|YES)     OPT_THEMES=1; return 0 ;;
      n|N|no|NO)       OPT_THEMES=0; return 0 ;;
      q|Q|quit|cancel) return 2 ;;
      *) printf '  Enter y or n. Press Enter for yes.\n' ;;
    esac
  done
}

choose_options() {
  local -a selected=()
  local group app
  MENU_BROWSER=""
  MENU_IDE=""
  MENU_MEDIA=""

  printf '\nDesktop setup\n\n'
  printf 'Choose what to install. Press Enter to keep the default.\n'
  printf 'Type q at any question to cancel.\n'

  menu_ask_browser || return $?
  menu_ask_ide || return $?
  menu_ask_media || return $?
  menu_ask_display || return $?
  menu_ask_gpu || return $?
  menu_ask_themes || return $?

  for group in "$MENU_BROWSER" "$MENU_IDE" "$MENU_MEDIA"; do
    for app in $group; do
      selected+=("$app")
    done
  done
  OPT_APPS="$(IFS=,; printf '%s' "${selected[*]}")"
  menu_summary
}