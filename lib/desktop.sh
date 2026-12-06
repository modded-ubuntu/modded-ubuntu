#!/usr/bin/env bash

DPI_DEFAULT=160
PULSE_PORT=4713

process_running() {
  pgrep -f "$1" >/dev/null 2>&1
}

display_number() {
  case "$1" in
    vnc) printf ':1' ;;
    *)   printf ':0' ;;
  esac
}

start_desktop() {
  local display="$CFG_DISPLAY" gpu="$CFG_GPU" dpi="$DPI_DEFAULT"
  local no_audio=0 lan=0 legacy=0 bgra=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --display) [ $# -ge 2 ] || die "--display needs a value"; display=$2; shift 2 ;;
      --gpu)     [ $# -ge 2 ] || die "--gpu needs a value"; gpu=$2; shift 2 ;;
      --dpi)     [ $# -ge 2 ] || die "--dpi needs a value"; dpi=$2; shift 2 ;;
      --no-audio) no_audio=1; shift ;;
      --lan)     lan=1; shift ;;
      --legacy)  legacy=1; shift ;;
      --force-bgra) bgra=1; shift ;;
      *) die "Unknown start option: $1" ;;
    esac
  done
  validate_display "$display" || die "Invalid display mode: $display"
  validate_gpu "$gpu" || die "Invalid GPU mode: $gpu"
  if [ "$gpu" = on ]; then gpu=virgl; fi
  if [ "$gpu" = auto ]; then
    if have virgl_test_server_android; then gpu=virgl; else gpu=off; fi
  fi
  [ -n "${CFG_USER:-}" ] || die "No user configured. Run: mu install"

  [ "$no_audio" = 1 ] || pulse_start
  if [ "$gpu" = virgl ]; then
    gpu_start || warn "GPU acceleration failed to start; continuing with software rendering."
  fi

  if [ "$display" != vnc ]; then
    x11_start "$dpi" "$legacy" "$bgra"
    session_start "$gpu"
  fi
  if [ "$display" != x11 ]; then
    vnc_start "$lan"
  fi

  notify "modded-ubuntu" "Desktop started ($display)."
  if [ "$display" != vnc ]; then
    log "Desktop started. Open Termux:X11 to see it."
  fi
  if [ "$display" != x11 ]; then
    log "VNC is listening on localhost:5901. Forward it with: adb forward tcp:5901 tcp:5901"
  fi
}


stop_desktop() {
  local all=0
  [ "${1:-}" = "--all" ] && all=1

  if [ -f "$MODDED_RUN_DIR/session.pid" ]; then
    local pid
    pid="$(cat "$MODDED_RUN_DIR/session.pid")"
    kill -TERM "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    rm -f "$MODDED_RUN_DIR/session.pid"
  fi
  if [ -f "$MODDED_RUN_DIR/x11.pid" ]; then
    local pid
    pid="$(cat "$MODDED_RUN_DIR/x11.pid")"
    kill -TERM "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    rm -f "$MODDED_RUN_DIR/x11.pid"
  fi
  if [ -f "$MODDED_RUN_DIR/gpu.pid" ]; then
    local pid
    pid="$(cat "$MODDED_RUN_DIR/gpu.pid")"
    kill -TERM "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    rm -f "$MODDED_RUN_DIR/gpu.pid"
  fi

  if process_running termux-x11; then
    pkill -f '^termux-x11' 2>/dev/null || true
  fi
  if process_running virgl_test_server_android; then
    pkill -f '^virgl_test_server_android' 2>/dev/null || true
  fi

  if container_exists "$CFG_CONTAINER"; then
    proot-distro login "$CFG_CONTAINER" --user "$CFG_USER" -- \
      bash -lc 'vncserver -kill :1 >/dev/null 2>&1 || true' >/dev/null 2>&1 || true
  fi
  [ "$all" = 1 ] && pulse_stop

  notify "modded-ubuntu" "Desktop stopped."
  log "Desktop stopped."
}

pulse_env() {
  if [ -z "${XDG_RUNTIME_DIR:-}" ] || [ ! -w "${XDG_RUNTIME_DIR:-/nonexistent}" ]; then
    export XDG_RUNTIME_DIR="$MODDED_TMP"
  fi
  mkdir -p "$XDG_RUNTIME_DIR/pulse" 2>/dev/null || true
  chmod 700 "$XDG_RUNTIME_DIR/pulse" 2>/dev/null || true
}

pulse_start() {
  if ! have pulseaudio; then
    warn "pulseaudio is not installed; audio is disabled."
    return 0
  fi
  pulse_env
  pulseaudio --start --exit-idle-time=-1 >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pactl info >/dev/null 2>&1 && break
    sleep 0.5
  done
  if ! pactl info >/dev/null 2>&1; then
    warn "PulseAudio is not responding. Run 'pulseaudio -vvv' in Termux to see why."
    return 1
  fi

  if ! pactl list short modules 2>/dev/null | grep -q 'module-aaudio-sink'; then
    pactl load-module module-aaudio-sink >/dev/null 2>&1 || true
  fi
  if ! pactl list short sinks 2>/dev/null | grep -q .; then
    pactl load-module module-sles-sink >/dev/null 2>&1 || true
  fi
  if ! pactl list short modules 2>/dev/null | grep -q 'module-native-protocol-tcp'; then
    pactl load-module module-native-protocol-tcp \
      auth-ip-acl=127.0.0.1 auth-anonymous=1 port="$PULSE_PORT" >/dev/null 2>&1 || true
  fi

  local sink
  sink="$(pactl list short sinks 2>/dev/null | awk '{print $2}' | grep -E 'aaudio|sles' | head -n1 || true)"
  [ -n "$sink" ] && pactl set-default-sink "$sink" >/dev/null 2>&1 || true
}

pulse_stop() {
  pulse_env
  have pulseaudio && pulseaudio --kill >/dev/null 2>&1 || true
}

pulse_running() {
  pulse_env
  have pactl && pactl info >/dev/null 2>&1
}

pulse_status() {
  pulse_env
  if pulse_running; then
    pactl info 2>/dev/null | grep -E 'Server Name|Default Sink|Default Source' || true
  else
    printf 'PulseAudio: not running\n'
  fi
}

gpu_start() {
  have virgl_test_server_android || { warn "virglrenderer-android is not installed."; return 1; }
  process_running virgl_test_server_android && return 0
  local log="$MODDED_STATE_DIR/gpu.log"
  setsid virgl_test_server_android --angle-gl >"$log" 2>&1 < /dev/null &
  echo $! >"$MODDED_RUN_DIR/gpu.pid"
  sleep 1
  if ! process_running virgl_test_server_android; then
    warn "virgl server exited; see $log"
    return 1
  fi
  export GALLIUM_DRIVER=virpipe MESA_NO_ERROR=1
  log "virgl server started."
}

gpu_stop() {
  if [ -f "$MODDED_RUN_DIR/gpu.pid" ]; then
    kill "$(cat "$MODDED_RUN_DIR/gpu.pid")" 2>/dev/null || true
    rm -f "$MODDED_RUN_DIR/gpu.pid"
  fi
  pkill -f '^virgl_test_server_android' 2>/dev/null || true
}

x11_start() {
  local dpi=${1:-$DPI_DEFAULT} legacy=${2:-0} bgra=${3:-0}
  have termux-x11 || die "The termux-x11 package is missing. Run: pkg install x11-repo termux-x11-nightly"
  if ! x11_app_installed; then
    die "The Termux:X11 app is not installed. Install it with: mu x11-apk"
  fi

  mkdir -p "$MODDED_TMP/.X11-unix" 2>/dev/null || true
  chmod 1777 "$MODDED_TMP/.X11-unix" 2>/dev/null || true
  am force-stop com.termux.x11 >/dev/null 2>&1 || true
  if process_running termux-x11 && [ ! -S "$MODDED_TMP/.X11-unix/X0" ]; then
    log "Replacing a stale X11 server (socket missing)."
    pkill -f '^termux-x11' 2>/dev/null || true
    sleep 1
  fi
  if ! process_running termux-x11; then
    local flags=(-ac -noreset -dpi "$dpi")
    [ "$legacy" = 1 ] && flags+=(-legacy-drawing)
    [ "$bgra" = 1 ] && flags+=(-force-bgra)
    setsid termux-x11 :0 "${flags[@]}" >"$MODDED_STATE_DIR/x11.log" 2>&1 < /dev/null &
    echo $! >"$MODDED_RUN_DIR/x11.pid"
  fi

  local ready=0
  for _ in $(seq 1 20); do
    if [ -S "$MODDED_TMP/.X11-unix/X0" ] &&
      proot-distro login "$CFG_CONTAINER" --user "$CFG_USER" --shared-tmp -- \
        xdpyinfo -display :0 >/dev/null 2>&1; then
      ready=1
      break
    fi
    sleep 0.5
  done
  if [ "$ready" != 1 ]; then
    warn "The X11 server did not accept connections; see $MODDED_STATE_DIR/x11.log"
    tail -n 20 "$MODDED_STATE_DIR/x11.log" 2>/dev/null || true
    return 1
  fi
  am start -n com.termux.x11/.MainActivity >/dev/null 2>&1 || true
  sleep 1
  return 0
}

session_start() {
  local gpu=${1:-off} display
  display="$(display_number x11)"
  local envs=(-e "DISPLAY=$display" -e "PULSE_SERVER=tcp:127.0.0.1:$PULSE_PORT" -e "NO_AT_BRIDGE=1")
  if [ "$gpu" = virgl ]; then
    envs+=(-e GALLIUM_DRIVER=virpipe -e MESA_NO_ERROR=1)
  fi

  local session_script="$MODDED_TMP/modded-session.sh"
  cat >"$session_script" <<EOF
#!/bin/sh
export XDG_RUNTIME_DIR=/tmp/runtime-$CFG_USER
mkdir -p "\$XDG_RUNTIME_DIR"
chmod 700 "\$XDG_RUNTIME_DIR"
exec dbus-run-session -- xfce4-session
EOF
  chmod 0755 "$session_script"

  setsid proot-distro login "$CFG_CONTAINER" \
    --user "$CFG_USER" --shared-tmp --redirect-ports \
    "${envs[@]}" -- /bin/sh /tmp/modded-session.sh \
    >"$MODDED_STATE_DIR/session.log" 2>&1 < /dev/null &
  echo $! >"$MODDED_RUN_DIR/session.pid"
  sleep 2
  if ! process_running xfce4-session; then
    warn "The XFCE session did not start; see $MODDED_STATE_DIR/session.log"
    tail -n 20 "$MODDED_STATE_DIR/session.log" 2>/dev/null || true
    return 1
  fi
  log "XFCE session started."
}

vnc_write_xstartup() {
  local home="/home/$CFG_USER"
  proot-distro login "$CFG_CONTAINER" --user "$CFG_USER" -- sh -c "
    mkdir -p '$home/.vnc'
    printf '%s\n' '#!/bin/sh' 'export XDG_RUNTIME_DIR=/tmp/runtime-$CFG_USER' 'mkdir -p \"\$XDG_RUNTIME_DIR\"' 'chmod 700 \"\$XDG_RUNTIME_DIR\"' 'exec dbus-run-session -- xfce4-session' > '$home/.vnc/xstartup'
    chmod 700 '$home/.vnc/xstartup'
  " >/dev/null 2>&1 || warn "Could not write the VNC startup script."
}

vnc_start() {
  local lan=${1:-0} localhost=yes
  [ "$lan" = 1 ] && localhost=no
  vnc_write_xstartup
  log "Starting VNC on display :1 (localhost=$localhost)."
  setsid proot-distro login "$CFG_CONTAINER" \
    --user "$CFG_USER" --shared-tmp --redirect-ports --no-kill-on-exit \
    -- bash -lc "vncserver :1 -geometry ${CFG_VNC_GEOMETRY:-1440x720} -depth 24 -localhost $localhost -xstartup /home/$CFG_USER/.vnc/xstartup" \
    >"$MODDED_STATE_DIR/vnc.log" 2>&1 < /dev/null &
  echo $! >"$MODDED_RUN_DIR/vnc.pid"
  sleep 4
  if ! pgrep -f 'Xtigervnc' >/dev/null 2>&1; then
    warn "VNC did not start; see $MODDED_STATE_DIR/vnc.log"
    tail -n 20 "$MODDED_STATE_DIR/vnc.log" 2>/dev/null || true
    return 1
  fi
}
mic_command() {
  pulse_env
  case "${1:-status}" in
    on)
      if ! pulse_running; then
        log "Audio is not running. Starting it now."
        pulse_start || die "Could not start audio. Start the desktop with: mu start"
      fi
      if pactl load-module module-sles-source >/dev/null 2>&1; then
        log "Microphone on. Allow microphone access for Termux:API if Android asks."
      else
        warn "Could not turn on the microphone. Check that Termux:API has the microphone permission."
      fi
      ;;
    off)
      if pulse_running; then
        pactl unload-module module-sles-source >/dev/null 2>&1 || true
        log "Microphone off."
      else
        log "Audio is not running."
      fi
      ;;
    status)
      if pulse_running; then
        pactl list short sources 2>/dev/null || true
      else
        printf 'Audio is not running. Start it with: mu start\n'
      fi
      ;;
    *)
      die "Usage: mu mic [on|off|status]"
      ;;
  esac
}

status_desktop() {
  local display="${CFG_DISPLAY:-x11}" installed=missing running=0
  if container_exists "$CFG_CONTAINER"; then installed=installed; fi
  if process_running termux-x11 || process_running Xtigervnc || process_running xfce4-session; then
    running=1
  fi

  printf 'mu %s\n\n' "$MODDED_VERSION"
  printf '  Container   %s (%s)\n' "$CFG_CONTAINER" "$installed"
  printf '  User        %s\n' "${CFG_USER:-unset}"
  printf '  Mode        %s\n' "${CFG_MODE:-source}"
  printf '  Display     %s\n' "$display"
  printf '  GPU         %s\n' "${CFG_GPU:-off}"
  printf '\n'
  if [ "$running" = 1 ]; then printf '  Desktop     running\n'; else printf '  Desktop     stopped\n'; fi
  if process_running termux-x11; then printf '  X11         running\n'; else printf '  X11         stopped\n'; fi
  if [ -S "$MODDED_TMP/.X11-unix/X0" ]; then
    if process_running termux-x11; then printf '  X11 socket  ok\n'; else printf '  X11 socket  stale\n'; fi
  else
    printf '  X11 socket  missing\n'
  fi
  if process_running xfce4-session; then printf '  XFCE        running\n'; else printf '  XFCE        stopped\n'; fi
  if process_running Xtigervnc; then printf '  VNC         running on localhost:5901\n'; else printf '  VNC         stopped\n'; fi
  if pulse_running; then printf '  Audio       running\n'; else printf '  Audio       stopped (mu start starts it)\n'; fi
  printf '  Disk        %s MB free\n' "$(free_space_mb "$HOME")"

  printf '\n'
  if [ "$installed" = missing ]; then
    printf 'Ubuntu is not installed. Run: mu install\n'
  elif [ "$running" = 1 ]; then
    printf 'The desktop is running.\n'
  else
    printf 'The desktop is stopped. Start it with: mu start\n'
  fi
  if [ "$installed" = installed ] && [ "$display" != vnc ] && ! x11_app_installed; then
    printf 'The Termux:X11 app is missing. Install it with: mu x11-apk\n'
  fi
}

doctor_all() {
  local failures=0 warnings=0
  local -a hints=()
  doctor_ok()   { printf '  %sok%s    %s\n' "$G" "$N" "$*"; }
  doctor_note() { printf '  %snote%s  %s\n' "$C" "$N" "$*"; warnings=$((warnings + 1)); }
  doctor_warn() { printf '  %swarn%s  %s\n' "$Y" "$N" "$*"; warnings=$((warnings + 1)); }
  doctor_fail() { printf '  %sFAIL%s  %s\n' "$R" "$N" "$*"; failures=$((failures + 1)); }
  hint() {
    local h
    for h in "${hints[@]}"; do
      if [ "$h" = "$1" ]; then return 0; fi
    done
    hints+=("$1")
  }

  printf 'mu doctor %s\n\nPhone\n' "$MODDED_VERSION"

  local sdk release model arch free_mb pdv
  sdk="$(android_sdk)"
  release="$(android_release)"
  model="$(device_model)"
  arch="$(device_abi)"

  if [ "$sdk" -ge 24 ] 2>/dev/null; then
    doctor_ok "Android $release (SDK $sdk), $model, $arch"
  else
    doctor_fail "Android $release is too old (SDK $sdk). Android 7.0 or newer is required."
    hint "Use a device with Android 7.0 or newer."
  fi

  free_mb="$(free_space_mb "$HOME")"
  if [ -n "$free_mb" ] && [ "$free_mb" -ge 3000 ]; then
    doctor_ok "${free_mb} MB free in \$HOME"
  else
    doctor_fail "Only ${free_mb:-unknown} MB free in \$HOME. At least 3000 MB is needed."
    hint "Free at least 3 GB: delete old backups or apps, then run mu doctor again."
  fi

  pdv=""
  if have proot-distro; then pdv="$(proot_distro_version)"; fi
  if [ -n "$pdv" ] && version_ge "$pdv" 5.0.0; then
    doctor_ok "proot-distro $pdv"
  else
    doctor_fail "proot-distro 5.0 or newer is required."
    hint "Install it: pkg install proot-distro"
  fi

  if [ "${CFG_DISPLAY:-x11}" = vnc ]; then
    doctor_ok "VNC display selected; the Termux:X11 app is optional"
  else
    if have termux-x11; then
      doctor_ok "termux-x11 package installed"
    else
      doctor_fail "termux-x11 package missing"
      hint "Install it: pkg install x11-repo termux-x11-nightly"
    fi
    if x11_app_installed; then
      doctor_ok "Termux:X11 app installed"
    else
      doctor_fail "Termux:X11 app missing"
      hint "Install the Termux:X11 app: mu x11-apk"
    fi
  fi

  if have termux-notification && have termux-clipboard-set; then
    doctor_ok "Termux:API commands available"
  else
    doctor_note "Termux:API is not installed; notifications and log copy are limited"
    hint "Install the Termux:API app, then run: pkg install termux-api"
  fi

  if ! have pulseaudio; then
    doctor_fail "PulseAudio is not installed"
    hint "Install it: pkg install pulseaudio"
  elif pulse_running; then
    doctor_ok "PulseAudio is running"
  else
    doctor_note "PulseAudio is not running; mu start starts it"
  fi

  printf '\nDesktop\n'
  if container_exists "$CFG_CONTAINER"; then
    doctor_ok "container '$CFG_CONTAINER' exists"
  else
    doctor_fail "container '$CFG_CONTAINER' is missing"
    hint "Install the desktop: mu install"
  fi

  if [ -z "${CFG_USER:-}" ]; then
    doctor_fail "no Ubuntu user is configured"
    hint "Finish the setup: mu install"
  elif container_exists "$CFG_CONTAINER"; then
    local checks
    checks="$(proot-distro login "$CFG_CONTAINER" --user "$CFG_USER" -- sh -c '
      command -v xfce4-session >/dev/null && echo xfce4-session
      command -v dbus-run-session >/dev/null && echo dbus-run-session
      command -v pactl >/dev/null && echo pactl
      command -v xdg-open >/dev/null && echo xdg-open
    ' 2>/dev/null || true)"
    local item
    for item in xfce4-session dbus-run-session pactl xdg-open; do
      if printf '%s\n' "$checks" | grep -qx "$item"; then
        doctor_ok "$item present"
      else
        doctor_warn "$item missing in the container"
        hint "Re-run the desktop setup: mu install --resume --yes --user $CFG_USER"
      fi
    done
  fi

  printf '\n'
  if [ "$failures" -eq 0 ] && [ "$warnings" -eq 0 ]; then
    printf '%sNo problems found.%s\n' "$G" "$N"
  elif [ "$failures" -eq 0 ]; then
    printf 'No failures. %d note(s).\n' "$warnings"
  else
    printf '%s%d failure(s), %d note(s).%s\n' "$R" "$failures" "$warnings" "$N"
  fi

  if [ "${#hints[@]}" -gt 0 ]; then
    printf '\nWhat to do\n'
    local h
    for h in "${hints[@]}"; do
      printf '  - %s\n' "$h"
    done
  fi
  [ "$failures" -eq 0 ]
}