<div align="center">

# Modded Ubuntu for Termux

### Ubuntu 26.04 and XFCE4 on Android, without root

[Ubuntu 26.04 LTS](https://ubuntu.com) · [Termux](https://termux.dev) · [XFCE 4.20](https://xfce.org) · Apache-2.0

![Version](https://img.shields.io/badge/version-3.1.0-blue)

</div>

Modded Ubuntu installs a complete Ubuntu desktop inside Termux with `proot-distro`. It uses Termux:X11 by default, keeps VNC as an optional remote mode, and includes scripts for audio, browsers, editors, backups, updates, and diagnostics.

## What you get

- One command install with non-interactive flags and resume support.
- Ubuntu 26.04 LTS from a pinned OCI image.
- XFCE 4.20 with Termux:X11 at native resolution.
- Optional VNC mode for a laptop or tablet on the same network.
- PulseAudio through AAudio, with a SLES fallback and a TCP bridge.
- Optional virgl acceleration with `virgl_test_server_android`.
- `mu doctor`, `mu update`, `mu backup`, `mu restore`, `mu reset`, `mu remove`, and `mu logs`.
- Firefox and Chromium wrappers that work under PRoot.
- Themed fonts, icons, wallpapers, and GTK themes, with checksums.

## Requirements

| Requirement | Details |
|---|---|
| Android | 7.0 or newer |
| Termux | 0.118 or newer, from F-Droid or GitHub |
| Architecture | arm64 recommended; armhf and x86_64 are best effort |
| Free space | 6 GB recommended, 3.5 GB for `--minimal` |
| Display app | Termux:X11 nightly for the default mode |
| VNC client | Optional, for `--display vnc` |

### Termux:X11 app

The desktop opens in the [Termux:X11](https://github.com/termux/termux-x11/releases/tag/nightly) app. The installer checks for it before the long download. If it is missing, the installer opens the download page and waits for you to install the universal APK.

You can also install it first. If Termux came from GitHub, the `sharedUid` APK avoids CPU deprioritisation when X11 is fullscreen. The installer downloads the matching `.deb` from the same nightly tag, because a mismatched app and package can show only a cursor.

## Install

```bash
pkg update
pkg install git -y
git clone https://github.com/modded-ubuntu/modded-ubuntu.git
cd modded-ubuntu
bash install.sh
```

The installer asks six things:

1. An Ubuntu username. Press Enter for `ubuntu`.
2. A password, typed twice. Nothing shows while you type; that is normal.
3. A browser, a code editor, and a media player. Press Enter for Firefox, no editor, and no player.
4. Where the desktop should appear: this phone with Termux:X11, another device with VNC, or both. Press Enter for this phone.
5. GPU acceleration: off, auto, or on. Press Enter for off.
6. Whether to install themes and wallpapers. Press Enter for yes.

If you chose Termux:X11, it then checks for the app and opens the download page if the app is missing. It installs the container, XFCE, audio, and the `mu` command. The first install takes 20 to 60 minutes. If it stops, the last lines tell you the log path and the exact command to resume.

Rerunning the installer on a finished install only refreshes the commands; it does not touch the container.

The default Ubuntu mirror is `azure.archive.ubuntu.com`; pass `--mirror URL` to use another archive.

### Install modes

Version 3.1 adds two ways to get the same desktop:

| Mode | What it does |
|---|---|
| `source` | Installs official `ubuntu:26.04` and runs the full apt bootstrap. Slower, fully transparent. |
| `base` | Pulls the minimal prebuilt Ubuntu + XFCE base, then runs the same user, app, and theme steps. Fast. |

The base contains no user, browser, IDE, media player, or theme pack. The installer still asks for those. See [docs/BASE_IMAGE.md](docs/BASE_IMAGE.md).

```bash
bash install.sh --mode base --yes --user yourname --password 'your password'
bash install.sh --mode source --yes --user yourname --password 'your password'
```

`source` is the default until the arm64 base image is published. Once it is published and pinned in `config/base-image`, `base` can become the default.

For a non-interactive install:

```bash
bash install.sh --yes --user yourname --password 'your password'
```

For a small install with no extra apps or themes:

```bash
bash install.sh --yes --user yourname --password 'your password' --minimal
```

## Start the desktop

```bash
mu start
```

With Termux:X11, the desktop opens in the X11 app at the phone's resolution. `mu start --display vnc` starts a VNC server on `localhost:5901` instead. For remote access, forward the port over ADB or pass `--lan` and use a VNC client.

```bash
mu stop
mu status
```

## Commands

`mu` is the short command. Every example also works as `modded`.

| Command | Purpose |
|---|---|
| `mu install` | Install or resume the Ubuntu desktop |
| `mu start` | Start X11 and the XFCE session |
| `mu start --display vnc` | Start VNC instead |
| `mu stop` | Stop the desktop session |
| `mu status` | Show container, display, audio, GPU, and disk state |
| `mu shell` | Open a shell in Ubuntu |
| `mu doctor` | Check the phone and the container, with fixes |
| `mu update` | Pull the latest scripts and re-apply them |
| `mu backup [file]` | Archive the container |
| `mu restore FILE` | Restore a container archive |
| `mu reset` | Reinstall the container from scratch |
| `mu remove` | Delete the container and the Termux commands |
| `mu apps` | List the apps you can add |
| `mu apps install firefox vlc` | Install one or more apps: `firefox`, `chromium`, `vscode`, `sublime`, `vlc`, `mpv` |
| `mu themes` | Install fonts, icons, wallpapers, and GTK themes |
| `mu gpu on` | Enable virgl (restart after) |
| `mu gpu auto` | Enable virgl when `virgl_test_server_android` is available |
| `mu mic on` | Load the microphone source |
| `mu x11-apk` | Open the Termux:X11 nightly download page |
| `mu logs` | Show the installer log |
| `mu logs --copy` | Copy the last 200 log lines to the clipboard |

Run `mu install --help` for every install flag.

## Audio

The installer starts PulseAudio in Termux, loads an AAudio sink, and exposes it to Ubuntu on `127.0.0.1:4713`. Inside the desktop, `PULSE_SERVER` is already set.

If audio stops after an Android update, run:

```bash
mu stop
mu start
```

Then check:

```bash
mu shell
pactl info
```

## GPU

GPU acceleration is off by default because it is device dependent. On Adreno devices, try:

```bash
pkg install virglrenderer-android
mu gpu on
mu restart
```

Verify inside Ubuntu:

```bash
mu shell
glxinfo -B
```

The renderer should contain `virgl`. If the desktop becomes unstable, run `mu gpu off` and restart.

## Android settings

Long-running PRoot sessions can be killed by Android's phantom process killer. On Android 12 and newer, enable Developer options, then turn on **Disable child process restrictions**. If you have ADB:

```bash
adb shell settings put global settings_enable_monitor_phantom_procs false
```

Also exempt Termux and Termux:X11 from battery optimisation, and keep Termux's wake lock active while the desktop runs. `mu start` takes a wake lock automatically.

## Update, backup, and remove

```bash
mu update
mu backup ~/ubuntu-backup.tar.xz
mu restore ~/ubuntu-backup.tar.xz
mu remove
```

`mu backup` uses `proot-distro backup`. Keep backups outside the container. `mu remove --purge` also deletes the saved config and logs.

## Upgrading from 2.x

Version 3 uses a new container layout and a new CLI. Back up anything important inside the old container, then:

```bash
cd modded-ubuntu
git pull
bash install.sh --user yourname
```

See [docs/MIGRATION.md](docs/MIGRATION.md) for details.

## Troubleshooting

Start with:

```bash
mu doctor
mu logs
```

Common fixes are in [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Development

The installer is Bash. Unit tests use plain shell so they run on Termux and in CI.

```bash
bash tests/syntax.sh
bash tests/run.sh
shellcheck -x install.sh modded lib/*.sh scripts/*.sh
```

See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for the ADB and SSH test workflow.

## Credits

The Ubuntu rootfs comes from [proot-distro](https://github.com/termux/proot-distro). The display server is [Termux:X11](https://github.com/termux/termux-x11). Themes and wallpapers are built from the project's own asset release.

## License

Apache-2.0. See [LICENSE](LICENSE).