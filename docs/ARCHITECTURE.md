# Architecture

## Install flow

```
Termux
  install.sh
    parse flags
    preflight (Android, ABI, space, proot-distro)
    install Termux packages
    proot-distro install ubuntu:26.04
    proot-distro login (root)
      scripts/bootstrap.sh
        apt install XFCE, dbus, audio tools
        create the Ubuntu user
        write the desktop profile
        install themes and apps
        write /var/lib/modded-ubuntu/installed-at
    install modded and ubuntu in $PREFIX/bin
    write ~/.config/modded-ubuntu/config

modded start
  pulse_start (AAudio, TCP bridge)
  gpu_start (optional virgl)
  x11_start (Termux:X11 and socket)
  proot-distro login --user --shared-x11 --shared-tmp
    dbus-run-session -- xfce4-session
```

## Files

| Path | Purpose |
|---|---|
| `install.sh` | Installer entry point |
| `modded` | CLI entry point |
| `lib/common.sh` | Logging, config, validation |
| `lib/args.sh` | Install flag parsing |
| `lib/termux.sh` | Preflight and Termux packages |
| `lib/container.sh` | proot-distro lifecycle |
| `lib/desktop.sh` | X11, VNC, audio, GPU, status, doctor |
| `scripts/bootstrap.sh` | In-container setup |
| `scripts/apps.sh` | Optional application installers |
| `scripts/themes.sh` | Checksummed desktop assets |
| `scripts/doctor.sh` | In-container diagnostics |
| `config/assets.sha256` | Asset checksums |

## Runtime paths

| Path | Purpose |
|---|---|
| `~/.config/modded-ubuntu/config` | Saved install choices |
| `~/.local/share/modded-ubuntu/src` | Installed CLI and scripts |
| `~/.local/state/modded-ubuntu/` | Logs and PID files |
| `$PREFIX/var/lib/proot-distro/containers/ubuntu` | Container rootfs |
| `/var/lib/modded-ubuntu/` in the container | Install markers |

## Design decisions

- X11 is the default because it avoids the VNC viewer, password, localhost port, and frame encoding. VNC remains for remote access.
- The container is ordinary Ubuntu from Docker Hub. The desktop is applied by `bootstrap.sh`, not baked into a custom image, so users can inspect and change it.
- Packages are installed in one apt transaction. The installer does not upgrade the whole system unless `modded update` asks for it.
- The script never deletes the `hicolor` icon theme. Missing fallback icons break applications across the desktop.
- Downloads are verified with SHA-256 before extraction.
- The CLI stores state as simple shell variables. There is no daemon and no database.


## Install modes

Version 3.1 has two install sources:

- `source`: official `ubuntu:26.04`, then the full bootstrap.
- `base`: a minimal prebuilt Ubuntu + XFCE image from `config/base-image`, then the same user, app, and theme steps.

The base image is built by `docker/base.Dockerfile` and `.github/workflows/base-image.yml`. It contains the desktop platform but no user, browser, IDE, media player, or theme pack. The bootstrap detects `/etc/modded-ubuntu/base` and skips the OS package installation. Extra apps trigger a single `apt-get update` before they are installed.

## Security model

PRoot is not a security boundary. It fakes system calls in user space and shares the Android kernel. The Ubuntu user has passwordless sudo inside the container. Browser sandboxes are adjusted so they start under PRoot. Do not run untrusted desktop applications or X clients and expect host isolation.

VNC listens on localhost by default. `--lan` is opt-in. Termux:X11 uses a Unix socket inside Termux's private `$TMPDIR`.