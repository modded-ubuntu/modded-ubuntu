#!/usr/bin/env bash
set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get install -y --no-install-recommends curl gnupg ca-certificates
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://download.sublimetext.com/sublimehq-pub.gpg |
  gpg --dearmor >/etc/apt/keyrings/sublime.gpg
cat >/etc/apt/sources.list.d/sublime-text.sources <<'EOF'
Types: deb
URIs: https://download.sublimetext.com/
Suites: apt/stable/
Components: main
Signed-By: /etc/apt/keyrings/sublime.gpg
EOF
apt-get update
apt-get install -y --no-install-recommends sublime-text
update-desktop-database /usr/share/applications >/dev/null 2>&1 || true