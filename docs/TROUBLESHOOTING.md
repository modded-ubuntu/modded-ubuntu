# Troubleshooting

Start with these two commands:

```bash
mu doctor
mu logs
```

`mu doctor` checks Android, Termux, proot-distro, the container, X11, audio, and the tools inside Ubuntu. It ends with a "What to do" list when it finds a problem. `mu logs` shows the installer log. The session log is at `~/.local/state/modded-ubuntu/session.log`.

## The installer stopped

Read the last lines. They name the log file and the command to continue. The full log is also available with:

```bash
mu logs
```

Fix the cause, then run:

```bash
bash install.sh --resume --yes --user yourname --password 'your password'
```

If the Ubuntu user already exists, you can leave out `--password`.

Nothing appears while you type a password. That is normal.

## The install stops with signal 9 or "Process completed"

Android 12 and newer kill processes that are not attached to a visible app. A PRoot desktop easily exceeds the limit.

1. Enable Developer options on Android.
2. Open **Settings > System > Developer options**.
3. Turn on **Disable child process restrictions**.

With ADB:

```bash
adb shell settings put global settings_enable_monitor_phantom_procs false
```

Also exempt Termux and Termux:X11 from battery optimisation. Keep the Termux wake lock on while the desktop runs. `mu start` takes one automatically.

## The install is slow

The first install downloads the Ubuntu image and the XFCE packages. Expect 20 to 60 minutes on a phone and a normal connection. The installer writes progress to `~/.local/state/modded-ubuntu/install.log`.

If the connection drops, the install stops. Reconnect, then run:

```bash
mu status
mu install --resume --yes --user yourname --password 'your password'
```

## Termux:X11 shows a black screen

Check the basics:

```bash
mu doctor
mu status
```

The X11 socket should exist:

```bash
ls -l "$TMPDIR/.X11-unix"
```

If only the cursor is visible, the Termux:X11 app and the `termux-x11-nightly` package are probably from different nightly builds. Reinstall the matching package and restart:

```bash
mu install --resume --yes --user yourname --password 'your password'
mu stop
mu start
```

If the socket is missing, read `~/.local/state/modded-ubuntu/x11.log`. If the socket exists but the screen stays black, restart with the compatibility drawing mode:

```bash
mu stop
mu start --legacy
```

If the colours are swapped, use:

```bash
mu start --force-bgra
```

Make sure the Termux:X11 app and the `termux-x11-nightly` package come from the same nightly. Update both, then restart.

## "The Termux:X11 app is not installed"

Install the nightly APK from [Termux:X11 releases](https://github.com/termux/termux-x11/releases/tag/nightly). Use the universal APK. The `sharedUid` APK only works with a GitHub-signed Termux app.

## No audio

Check the Termux side:

```bash
pulseaudio --kill
mu start
pactl info
```

`pactl info` should show `Server Name: pulseaudio` and an `AAudio_sink` default sink. Inside Ubuntu:

```bash
mu shell
pactl info
```

If the guest cannot connect, confirm that `PULSE_SERVER` is set:

```bash
echo "$PULSE_SERVER"
```

It should be `tcp:127.0.0.1:4713`.

## Audio works, but the microphone does not

The default setup has no microphone source. Android also needs the `RECORD_AUDIO` permission. Load one with:

```bash
mu mic on
```

If that fails, grant the microphone permission to Termux:API and try again.

## Firefox tabs crash

The installer sets `MOZ_FAKE_NO_SANDBOX=1` and `MOZ_SHM_NO_SEALS=1` in `/etc/profile.d/90-modded-ubuntu.sh`. Check that the file is loaded:

```bash
mu shell
echo "$MOZ_FAKE_NO_SANDBOX"
```

If it is empty, open a new shell. If tabs still crash, check free memory and close other apps.

## Chromium does not start

The XtraDeb package is required because the Ubuntu package is a snap stub. Check:

```bash
mu shell
apt-cache policy chromium
```

If no candidate exists for your Ubuntu release, Chromium is not available from XtraDeb yet. Use Firefox, or install a Chromium build for your architecture manually.

## New applications do not appear in the menu

The installer refreshes the desktop database after app installs. If you installed something yourself, run:

```bash
mu shell
sudo update-desktop-database /usr/share/applications
xfce4-panel --restart
```

## `sudo` fails or asks for a password

Ubuntu 26.04 may use `sudo-rs`. The installer writes a NOPASSWD rule for the desktop user. If you changed the user or the rule, recreate it:

```bash
mu shell
sudo visudo -f /etc/sudoers.d/90-modded-ubuntu
```

The expected line is:

```
yourname ALL=(ALL:ALL) NOPASSWD:ALL
```

## VNC does not connect

By default VNC listens on `localhost` only. Forward the port over ADB:

```bash
adb forward tcp:5901 tcp:5901
```

Then connect a VNC viewer to `127.0.0.1:5901`. To listen on the local network, run `mu start --display vnc --lan` and use a strong password.

## A 32-bit device is missing apps

Ubuntu 26.04 and several third-party repositories have limited or no armhf packages. The installer warns on 32-bit devices. Firefox and XFCE usually work; Chromium, VS Code, and Sublime may not.

## Out of disk space

Check the container size:

```bash
du -sh "$PREFIX/var/lib/proot-distro/containers/ubuntu"
df -h "$HOME"
```

Remove cached images and unused packages:

```bash
proot-distro clear-cache
mu shell
sudo apt-get autoremove
sudo apt-get clean
```

## Start over without losing a backup

```bash
mu backup ~/ubuntu-backup.tar.xz
mu reset
```

To restore:

```bash
mu restore ~/ubuntu-backup.tar.xz
```