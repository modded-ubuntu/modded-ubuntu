# syntax=docker/dockerfile:1

# Minimal platform layer for modded-ubuntu. It contains the desktop, display,
# audio, and diagnostic packages but no user, browser, IDE, media player, or
# theme pack. The installer still asks the user what they want.
FROM ubuntu:26.04@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd

ENV DEBIAN_FRONTEND=noninteractive
ENV TZ=Etc/UTC

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl wget gnupg sudo locales tzdata \
      dbus dbus-x11 at-spi2-core polkitd \
      x11-utils x11-xserver-utils xdg-utils desktop-file-utils \
      fonts-dejavu-core fonts-noto-core adwaita-icon-theme \
      pulseaudio-utils mesa-utils libgl1-mesa-dri \
      xfce4 xfce4-goodies xfce4-terminal thunar \
      tigervnc-standalone-server tigervnc-common tigervnc-tools \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /etc/modded-ubuntu \
 && touch /etc/modded-ubuntu/base

LABEL org.opencontainers.image.title="modded-ubuntu base"
LABEL org.opencontainers.image.description="Ubuntu 26.04 and XFCE 4.20 base for Termux, without user apps or themes"
LABEL org.opencontainers.image.source="https://github.com/modded-ubuntu/modded-ubuntu"
LABEL org.opencontainers.image.licenses="Apache-2.0"

CMD ["/bin/bash"]