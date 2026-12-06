#!/usr/bin/env bash
set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get install -y --no-install-recommends ca-certificates curl gnupg

rm -f /etc/apt/sources.list.d/mozillateam*.list
rm -f /etc/apt/sources.list.d/mozillateam*.sources
rm -f /etc/apt/preferences.d/mozilla-firefox
rm -f /etc/apt/trusted.gpg.d/firefox.gpg

install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://packages.mozilla.org/apt/repo-signing-key.gpg |
  gpg --dearmor >/etc/apt/keyrings/packages.mozilla.org.gpg

cat >/etc/apt/sources.list.d/mozilla.sources <<'EOF'
Types: deb
URIs: https://packages.mozilla.org/apt
Suites: mozilla
Components: main
Signed-By: /etc/apt/keyrings/packages.mozilla.org.gpg
EOF

cat >/etc/apt/preferences.d/mozilla-firefox <<'EOF'
Package: firefox*
Pin: origin packages.mozilla.org
Pin-Priority: 1001
EOF

apt-get update
candidate=$(apt-cache policy firefox | awk '/Candidate:/ {print $2; exit}')
case "$candidate" in
  ""|*snap*)
    echo "Mozilla's repository did not provide a real Firefox package (candidate: ${candidate:-none})." >&2
    exit 1
    ;;
esac
apt-get install -y --allow-downgrades --no-install-recommends firefox

cat >/usr/local/bin/firefox <<'EOF'
#!/bin/sh
export MOZ_FAKE_NO_SANDBOX=1
export MOZ_SHM_NO_SEALS=1
exec /usr/bin/firefox "$@"
EOF
chmod 0755 /usr/local/bin/firefox

for desktop in /usr/share/applications/firefox.desktop /usr/share/applications/firefox-esr.desktop; do
  [ -f "$desktop" ] || continue
  sed -i 's|^Exec=firefox|Exec=/usr/local/bin/firefox|' "$desktop"
done
update-desktop-database /usr/share/applications >/dev/null 2>&1 || true