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

menu_summary() {
  local answer apps
  apps="$(printf '%s' "${OPT_APPS:-}" | tr ',' ' ')"
  printf '\n  Summary\n'
  printf '    Apps      %s\n' "${apps:-none}"
  printf '    Themes    %s\n' "$([ "${OPT_THEMES:-1}" = 1 ] && printf yes || printf no)"
  printf '    Audio     automatic\n'
  printf '    Microphone off, turn on later with: mu mic on\n'
  printf '\n  Press Enter to install, or type q to cancel: '
  read -r answer || return 1
  case "${answer:-}" in
    q|Q|quit|cancel) return 2 ;;
  esac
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
  menu_ask_themes || return $?

  for group in "$MENU_BROWSER" "$MENU_IDE" "$MENU_MEDIA"; do
    for app in $group; do
      selected+=("$app")
    done
  done
  OPT_APPS="$(IFS=,; printf '%s' "${selected[*]}")"
  menu_summary
}