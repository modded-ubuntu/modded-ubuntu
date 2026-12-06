#!/usr/bin/env bash
set -Eeuo pipefail

USER_NAME=${1:-}
[ -n "$USER_NAME" ] || { echo "themes.sh needs a username" >&2; exit 1; }

BASE=${MODDED_ASSET_BASE:-https://github.com/modded-ubuntu/modded-ubuntu/releases/download/config}
SHA_FILE=/root/modded-ubuntu/config/assets.sha256
ASSET_DIR=/tmp/modded-assets
mkdir -p "$ASSET_DIR"

assets=(fonts.tar.gz icons.tar.gz wallpaper.tar.gz gtk-themes.tar.gz ubuntu-settings.tar.gz)
for asset in "${assets[@]}"; do
  echo "Downloading $asset"
  curl -fL --retry 3 --retry-delay 2 -o "$ASSET_DIR/$asset" "$BASE/$asset"
done

if [ -f "$SHA_FILE" ]; then
  ( cd "$ASSET_DIR" && sha256sum -c "$SHA_FILE" )
else
  echo "Missing checksum manifest $SHA_FILE; refusing to extract unverified assets." >&2
  exit 1
fi

mkdir -p /usr/local/share/fonts /usr/share/icons /usr/share/backgrounds/xfce /usr/share/themes
tar -xzf "$ASSET_DIR/fonts.tar.gz" -C /usr/local/share/fonts/
tar -xzf "$ASSET_DIR/icons.tar.gz" -C /usr/share/icons/
tar -xzf "$ASSET_DIR/wallpaper.tar.gz" -C /usr/share/backgrounds/xfce/
tar -xzf "$ASSET_DIR/gtk-themes.tar.gz" -C /usr/share/themes/
tar -xzf "$ASSET_DIR/ubuntu-settings.tar.gz" -C "/home/$USER_NAME/"

chown -R "$USER_NAME:$USER_NAME" "/home/$USER_NAME"

if [ -f /usr/share/backgrounds/xfce/wallpaper1.png ]; then
  install -d /usr/share/xfce4/backdrops
  if [ ! -e /usr/share/xfce4/backdrops/xubuntu-wallpaper.png ]; then
    cp /usr/share/backgrounds/xfce/wallpaper1.png /usr/share/xfce4/backdrops/xubuntu-wallpaper.png
  fi
fi

fc-cache -f >/dev/null 2>&1 || true
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  find /usr/share/icons -maxdepth 2 -name index.theme -printf '%h\n' |
    while read -r theme; do gtk-update-icon-cache -f -t "$theme" >/dev/null 2>&1 || true; done
fi
update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
update-mime-database /usr/share/mime >/dev/null 2>&1 || true
echo "Themes installed."