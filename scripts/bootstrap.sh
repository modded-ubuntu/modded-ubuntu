#!/usr/bin/env bash
set -Eeuo pipefail

ENV_FILE=/run/modded-ubuntu/bootstrap.env
[ -f "$ENV_FILE" ] || { echo "Missing $ENV_FILE" >&2; exit 1; }
# shellcheck disable=SC1090
. "$ENV_FILE"

MODDED_USER=${MODDED_USER:-ubuntu}
MODDED_DESKTOP=${MODDED_DESKTOP:-xfce}
MODDED_DISPLAY=${MODDED_DISPLAY:-x11}
MODDED_APPS=${MODDED_APPS:-}
MODDED_THEMES=${MODDED_THEMES:-1}
MODDED_RESUME=${MODDED_RESUME:-0}
MODDED_UPGRADE=${MODDED_UPGRADE:-0}
MODDED_MODE=${MODDED_MODE:-source}

[ "$(id -u)" -eq 0 ] || { echo "bootstrap.sh must run as root" >&2; exit 1; }

LOG=/var/log/modded-ubuntu/bootstrap.log
mkdir -p "$(dirname "$LOG")" /var/lib/modded-ubuntu
exec > >(tee -a "$LOG") 2>&1

rc=0
trap 'rc=$?; echo "bootstrap failed (exit $rc); see $LOG" >&2; exit $rc' ERR
export DEBIAN_FRONTEND=noninteractive
export TZ=Etc/UTC

echo "== modded-ubuntu bootstrap =="
echo "user=$MODDED_USER mode=$MODDED_MODE desktop=$MODDED_DESKTOP display=$MODDED_DISPLAY apps=$MODDED_APPS themes=$MODDED_THEMES"

if [ "$MODDED_MODE" = base ] && [ ! -f /etc/modded-ubuntu/base ]; then
  echo "Base image marker missing; falling back to source mode." >&2
  MODDED_MODE=source
fi

if [ "$MODDED_MODE" = base ]; then
  echo "Prebuilt base image detected; skipping OS package installation."
else
  MIRROR=${MODDED_APT_MIRROR:-}
  if [ -n "$MIRROR" ]; then
    if [ -f /etc/apt/sources.list.d/ubuntu.sources ]; then
      sed -i "s|http://archive.ubuntu.com/ubuntu/|$MIRROR|g; s|http://security.ubuntu.com/ubuntu/|$MIRROR|g" /etc/apt/sources.list.d/ubuntu.sources
    fi
    if [ -f /etc/apt/sources.list ]; then
      sed -i "s|http://archive.ubuntu.com/ubuntu/|$MIRROR|g; s|http://security.ubuntu.com/ubuntu/|$MIRROR|g" /etc/apt/sources.list
    fi
  fi

  apt-get update

  BASE_PACKAGES=(
    ca-certificates curl wget gnupg sudo locales tzdata
    dbus dbus-x11 at-spi2-core polkitd
    x11-utils x11-xserver-utils xdg-utils desktop-file-utils
    fonts-dejavu-core fonts-noto-core adwaita-icon-theme
    pulseaudio-utils mesa-utils libgl1-mesa-dri
  )
  DESKTOP_PACKAGES=(xfce4 xfce4-goodies xfce4-terminal thunar)
  VNC_PACKAGES=(tigervnc-standalone-server tigervnc-common tigervnc-tools)

  apt-get install -y --no-install-recommends "${BASE_PACKAGES[@]}" "${DESKTOP_PACKAGES[@]}" "${VNC_PACKAGES[@]}"

fi

sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen 2>/dev/null || true
sed -i 's/^# *bn_BD.UTF-8/bn_BD.UTF-8/' /etc/locale.gen 2>/dev/null || true
locale-gen >/dev/null 2>&1 || true
update-locale LANG=en_US.UTF-8 >/dev/null 2>&1 || true

USER_CREATED=0
if ! id "$MODDED_USER" >/dev/null 2>&1; then
  useradd -m -s /bin/bash "$MODDED_USER"
  USER_CREATED=1
fi
usermod -aG sudo "$MODDED_USER"

if [ "$USER_CREATED" = 1 ] && [ -z "${MODDED_PASSWORD:-}" ]; then
  echo "User $MODDED_USER was created without a password. Re-run with --password." >&2
  exit 1
fi
if [ -n "${MODDED_PASSWORD:-}" ] && { [ "$USER_CREATED" = 1 ] || [ "$MODDED_RESUME" != 1 ]; }; then
  printf '%s:%s\n' "$MODDED_USER" "$MODDED_PASSWORD" | chpasswd
fi

printf '%s ALL=(ALL:ALL) NOPASSWD:ALL\n' "$MODDED_USER" >/etc/sudoers.d/90-modded-ubuntu
chmod 0440 /etc/sudoers.d/90-modded-ubuntu

install -d -m 0700 -o "$MODDED_USER" -g "$MODDED_USER" "/home/$MODDED_USER"
install -d -m 0700 -o "$MODDED_USER" -g "$MODDED_USER" "/tmp/runtime-$MODDED_USER"

DISPLAY_VALUE=:0
[ "$MODDED_DISPLAY" = vnc ] && DISPLAY_VALUE=:1
cat >/etc/profile.d/90-modded-ubuntu.sh <<EOF
export DISPLAY=$DISPLAY_VALUE
export PULSE_SERVER=tcp:127.0.0.1:4713
export NO_AT_BRIDGE=1
export MOZ_FAKE_NO_SANDBOX=1
export MOZ_SHM_NO_SEALS=1
export XDG_RUNTIME_DIR=/tmp/runtime-$MODDED_USER
EOF
chmod 0644 /etc/profile.d/90-modded-ubuntu.sh

TERMUX_OPEN=${MODDED_TERMUX_OPEN:-/data/data/com.termux/files/usr/bin/termux-open}
if [ -x "$TERMUX_OPEN" ]; then
  cat >/usr/local/bin/xdg-open <<EOF
#!/bin/sh
exec "$TERMUX_OPEN" "\$@"
EOF
  chmod 0755 /usr/local/bin/xdg-open
fi

if [ -x /usr/bin/vncpasswd ] && [ -n "${MODDED_PASSWORD:-}" ]; then
  install -d -m 0700 -o "$MODDED_USER" -g "$MODDED_USER" "/home/$MODDED_USER/.vnc"
  printf '%s\n' "$MODDED_PASSWORD" | vncpasswd -f >"/home/$MODDED_USER/.vnc/passwd"
  chmod 0600 "/home/$MODDED_USER/.vnc/passwd"
  chown "$MODDED_USER:$MODDED_USER" "/home/$MODDED_USER/.vnc/passwd"
fi

if [ "$MODDED_THEMES" = 1 ]; then
  bash /root/modded-ubuntu/scripts/themes.sh "$MODDED_USER" || echo "warning: theme setup failed"
fi

if [ "$MODDED_MODE" = base ] && [ -n "$MODDED_APPS" ]; then
  apt-get update
fi

if [ -n "$MODDED_APPS" ]; then
  bash /root/modded-ubuntu/scripts/apps.sh "$MODDED_APPS" || echo "warning: one or more apps failed"
fi

update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
update-mime-database /usr/share/mime >/dev/null 2>&1 || true
fc-cache -f >/dev/null 2>&1 || true

if [ "$MODDED_UPGRADE" = 1 ]; then
  apt-get -y upgrade
  apt-get -y autoremove
fi

date -u +"%Y-%m-%dT%H:%M:%SZ" >/var/lib/modded-ubuntu/installed-at
printf '%s\n' "$MODDED_USER" >/var/lib/modded-ubuntu/user
echo "== bootstrap complete =="