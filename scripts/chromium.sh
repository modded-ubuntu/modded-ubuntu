#!/usr/bin/env bash
set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get install -y --no-install-recommends software-properties-common
add-apt-repository -y ppa:xtradeb/apps
apt-get update
candidate=$(apt-cache policy chromium | awk '/Candidate:/ {print $2; exit}')
if [ -z "$candidate" ] || [ "$candidate" = "(none)" ]; then
  echo "No Chromium package is available from XtraDeb for this release." >&2
  exit 1
fi
apt-get install -y --no-install-recommends chromium

cat >/usr/local/bin/chromium <<'EOF'
#!/bin/sh
exec /usr/bin/chromium --no-sandbox --disable-dev-shm-usage "$@"
EOF
chmod 0755 /usr/local/bin/chromium

for desktop in /usr/share/applications/*chromium*.desktop; do
  [ -f "$desktop" ] || continue
  sed -i 's|^Exec=chromium|Exec=/usr/local/bin/chromium|' "$desktop"
  sed -i 's|^Exec=chromium-browser|Exec=/usr/local/bin/chromium|' "$desktop"
done
update-desktop-database /usr/share/applications >/dev/null 2>&1 || true