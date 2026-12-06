# Changelog

## [3.1.0] - 2026-12-06

### Added

- `--mode source|base` for installs. `source` uses official Ubuntu and the full bootstrap; `base` pulls a minimal prebuilt Ubuntu + XFCE image.
- `--base-image REF` to override the image in `config/base-image`.
- `docker/base.Dockerfile` and `.github/workflows/base-image.yml` to build and publish the arm64 base to GHCR with provenance and an SBOM.
- The arm64 base image is published at `ghcr.io/modded-ubuntu/base:26.04-xfce` and pinned by digest.
- `docs/BASE_IMAGE.md` with build, publish, digest pinning, and test steps.
- `modded status` now shows the install mode.
- `modded themes` installs the optional font, icon, wallpaper, and GTK theme pack.
- `modded mic on|off|status` loads or unloads the microphone source.
- `modded x11-apk` opens the Termux:X11 nightly download page.
- `modded logs --copy` copies the installer log with `termux-clipboard-set`.
- `--vnc-geometry WxH` sets the VNC screen size.
- `modded gpu auto` enables virgl when `virgl_test_server_android` is installed.
- Interactive install menu for browser, IDE, media player, and themes. `--yes`, `--apps`, and `--minimal` skip it.
- `mu` is the short command. `modded` remains an alias.
- `modded shell` no longer warns about a missing X11 socket directory.
- `modded doctor` detects the Termux:X11 app correctly on the Termux PTY.

### Changed

- The installer refuses `--mode base` when no image is configured.
- The bootstrap skips OS package installation when the base image marker is present, and only refreshes apt when extra apps are requested.
- `modded` reads its version from `VERSION`.
- `config/base-image` holds the default base reference.
- XFCE is the supported desktop for this release. LXQt support is deferred until it is tested.
- `install.sh` now writes the installer log, so `modded logs` has content.
- `remove` stops the desktop and removes the old `~/.sound` file.
- A resumed install that has to create the user now requires `--password` instead of leaving the account passwordless.
- `bash install.sh --yes` now defaults to the valid `ubuntu` user.
- The installer is guided: a short welcome, username and password with confirmation, then the app, display, GPU, and theme choices. Invalid menu input is re-asked, and `q` cancels without changing anything.
- The installer checks for the Termux:X11 app before the long download and offers the download page instead of failing later at `mu start`.
- A failed install prints the log path and the exact `--resume` command, including preflight and password errors.
- `mu doctor` ends with a "What to do" list and separates failures from notes.
- `mu status` is a readable summary that ends with the next command.
- `mu apps` lists the available apps. `mu apps install` accepts spaces and rejects unknown names.
- `mu install` now works from the installed copy, not only from the cloned repo.
- Non-interactive installs require `--password`; the installer no longer generates a password that could be written to the log.
- The non-interactive default is Firefox only, not Firefox and Chromium.
- The Termux:X11 `.deb` download picks the device architecture.
- The installer and commands work in a Termux shell that does not set `TMPDIR`, such as an ADB session.
- `mu start` exports the Termux temp dir and creates the X11 socket directory, so the display also starts from an ADB or `run-as` session.
- VNC starts XFCE with D-Bus through an explicit `~/.vnc/xstartup`, instead of exiting through TigerVNC's default session script.
- The installed `mu` command runs directly on Termux. The installed copy uses Termux's bash path instead of `/usr/bin/env`, which Termux does not have.
- `mu --version` works as well as `mu version`.

### Notes

- The base image is a platform layer, not a finished distro. It keeps the browser, IDE, media player, desktop, display, and theme choices with the user.
- `source` remains the default for this release. The arm64 base image is published and pinned by digest in `config/base-image`.

## [3.0.0] - 2026-12-06

This is a full rewrite of the installer and the runtime commands. It replaces the two-phase VNC-only setup with a single, idempotent, Termux:X11-first release.

### Added

- `install.sh` with flags for user, password, distro, container, desktop, display, GPU, apps, themes, resume, and non-interactive installs.
- `modded` CLI with `install`, `start`, `stop`, `restart`, `status`, `shell`, `doctor`, `update`, `backup`, `restore`, `reset`, `remove`, `gpu`, `apps`, `logs`, and `version`.
- Termux:X11 as the default display path, with VNC as an optional remote mode.
- PulseAudio startup with AAudio, a SLES fallback, a TCP bridge on 127.0.0.1:4713, and `XDG_RUNTIME_DIR` handling.
- Optional virgl acceleration through `virgl_test_server_android`.
- `modded doctor` checks for Android, Termux, proot-distro, the container, X11, audio, and inside-container tools.
- `modded backup`, `restore`, and `reset` built on proot-distro 5.x.
- `modded update` that pulls the source, refreshes the installed scripts, and re-applies the bootstrap.
- Preflight checks for Android version, ABI, free space, proot-distro version, and Android background restrictions.
- SHA-256 checksums for theme, font, icon, and wallpaper downloads.
- GitHub Actions for ShellCheck, syntax checks, unit tests, and version consistency.
- Issue templates, a pull request template, `CONTRIBUTING.md`, and `SECURITY.md`.
- `docs/TROUBLESHOOTING.md`, `docs/MIGRATION.md`, `docs/ARCHITECTURE.md`, and `docs/DEVELOPMENT.md`.

### Changed

- Uses proot-distro 5.x and installs `ubuntu:26.04` from Docker Hub.
- Installs packages in one apt transaction instead of one package at a time.
- No longer runs `apt upgrade` during a normal install. Updates are explicit.
- Firefox uses the official Mozilla repository and the `MOZ_FAKE_NO_SANDBOX=1` and `MOZ_SHM_NO_SEALS=1` environment.
- Chromium uses XtraDeb with the release codename detected at runtime.
- VS Code and Sublime use `/etc/apt/keyrings` and `.sources` files.
- The desktop profile sets `DISPLAY`, `PULSE_SERVER`, `NO_AT_BRIDGE`, and the Mozilla variables.
- `xdg-open` inside Ubuntu delegates to `termux-open`.
- Re-running `install.sh` on a finished install refreshes the CLI and exits instead of reinstalling.

### Fixed

- VNC is no longer hardcoded to display `:1` while the session uses another display.
- PulseAudio modules load after the daemon starts, and `XDG_RUNTIME_DIR` is set before startup.
- Firefox no longer relies on Chromium's `--no-sandbox` flag.
- The installer no longer deletes the `hicolor` icon theme.
- Desktop and MIME databases are refreshed after application installs.
- `remove.sh` no longer leaves a PulseAudio module line behind.
- `setup.sh` and `remove.sh` are compatibility wrappers around the new commands.
- The global bwrap shim and the vendored proot-distro 3.5.0 script were removed.

### Removed

- `distro/gui.sh`, `distro/user.sh`, `distro/proot-distro.sh`, the old VNC scripts, and the old per-app installers.
- `curl --insecure` and remote scripts piped into `sudo bash`.

## [2.1.0] - 2026-09-02

### Added

- Ubuntu 26.04 support.
- Automated `user.sh` execution in `setup.sh`.
- Bubblewrap sandbox shims for PRoot.
- Debian repository fallback for Chromium.
- Mozilla PPA migration for Firefox.
- Modular app installers.
- Idempotent configuration markers.
- Samsung audio fixes.
- `tigervnc-tools`.

### Changed

- Non-interactive APT setup.
- GPG keyrings instead of `apt-key`.
- Shell refactoring and heredocs.
- XtraDeb setup updates.
- New banner and progress messages.

### Fixed

- Chromium sandbox and launch.
- `bwrap_fix()` hang.
- Distro setup failure.
- User and sudo persistence.
- Script syntax and quoting errors.

## [2.0.0] - 2023-01-20

### Added

- Browser, IDE, and media player choices.
- Breeze cursor, Kora icons, custom config, wallpapers, and Nerd Fonts.

### Changed

- Installer UI, wallpaper, font, and theme defaults.

### Fixed

- Firefox installer, repository errors, and stability issues.