#!/usr/bin/env bash
set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive
arch=$(dpkg --print-architecture)
apt-get install -y --no-install-recommends curl gnupg ca-certificates
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://packages.microsoft.com/keys/microsoft.asc |
  gpg --dearmor >/etc/apt/keyrings/microsoft.gpg
cat >/etc/apt/sources.list.d/vscode.sources <<EOF
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: $arch
Signed-By: /etc/apt/keyrings/microsoft.gpg
EOF
apt-get update
apt-get install -y --no-install-recommends code

for desktop in /usr/share/applications/code.desktop /usr/share/applications/code-url-handler.desktop; do
  [ -f "$desktop" ] || continue
  sed -i 's|/usr/share/code/code --unity-launch|/usr/share/code/code --no-sandbox --unity-launch|' "$desktop"
  sed -i 's|/usr/share/code/code --new-window|/usr/share/code/code --no-sandbox --new-window|' "$desktop"
done
update-desktop-database /usr/share/applications >/dev/null 2>&1 || true