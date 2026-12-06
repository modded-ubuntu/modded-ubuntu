#!/usr/bin/env bash
set -u

echo "container checks"
echo "  kernel: $(uname -srm)"
echo "  user: $(id -un 2>/dev/null || echo unknown)"
echo "  display: ${DISPLAY:-unset}"
echo "  pulse: ${PULSE_SERVER:-unset}"

for cmd in xfce4-session dbus-run-session dbus-launch pactl xdg-open; do
  if command -v "$cmd" >/dev/null 2>&1; then
    echo "  ok   $cmd"
  else
    echo "  warn $cmd missing"
  fi
done

if [ -S /tmp/.X11-unix/X0 ]; then
  echo "  ok   X11 socket /tmp/.X11-unix/X0"
else
  echo "  warn X11 socket missing"
fi

if command -v pactl >/dev/null 2>&1; then
  if pactl info >/dev/null 2>&1; then
    echo "  ok   PulseAudio server reachable"
  else
    echo "  warn PulseAudio server not reachable"
  fi
fi

if [ -n "${DISPLAY:-}" ] && command -v glxinfo >/dev/null 2>&1; then
  renderer=$(glxinfo -B 2>/dev/null | awk -F': ' '/OpenGL renderer string/ {print $2; exit}')
  [ -n "$renderer" ] && echo "  ok   OpenGL renderer: $renderer"
fi