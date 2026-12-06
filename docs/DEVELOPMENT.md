# Development and on-device testing

The project targets Termux on Android. Unit tests run anywhere Bash runs. Integration tests run on a real phone.

## Local checks

```bash
bash tests/syntax.sh
bash tests/run.sh
shellcheck -x install.sh modded lib/*.sh scripts/*.sh
```

## Phone over ADB

```bash
adb connect PHONE_IP:5555
adb devices -l
```

`adb shell run-as com.termux` only works on a debuggable Termux build, normally the GitHub debug APK. It gives the app UID but not the Termux environment. Export `HOME`, `PREFIX`, `TMPDIR`, `PATH`, `LD_LIBRARY_PATH`, and `TERMUX_VERSION` before running commands.

For long installs, SSH is easier and gives a proper login shell.

## SSH into Termux

Install `openssh` in Termux, add your public key to `~/.ssh/authorized_keys`, and start the server:

```bash
pkg install openssh
sshd -p 8022
```

From the laptop:

```bash
adb forward tcp:8022 tcp:8022
ssh -i ~/.ssh/termux_key -p 8022 TERMUX_USER@127.0.0.1
```

The Android user name is the Termux UID, for example `u0_a123`. If the SSH login shell does not load `$PREFIX`, add a `ForceCommand` wrapper that exports `HOME`, `PREFIX`, `TMPDIR`, `PATH`, and `LD_LIBRARY_PATH`, then execs `$PREFIX/bin/login` for interactive sessions or `bash -lc "$SSH_ORIGINAL_COMMAND"` for commands.

## Run an install in the background

```bash
nohup bash install.sh --yes --user desk --password testpass --minimal \
  > ~/mub-install.log 2>&1 < /dev/null &
echo $? > ~/mub-install.exit
```

Over SSH:

```bash
tail -f ~/mub-install.log
cat ~/mub-install.exit
```

## Visual checks with ADB

```bash
adb shell am start -n com.termux.x11/.MainActivity
adb shell screencap -p /sdcard/shot.png
adb pull /sdcard/shot.png
adb shell input tap 540 1200
adb shell input text 'hello'
adb shell input keyevent 4
```

Use `uiautomator dump /sdcard/window.xml` to inspect the UI hierarchy.

## Test matrix

| Test | Evidence |
|---|---|
| Fresh install | `modded install --yes --minimal` exits 0 |
| Idempotent install | second run exits 0 without reinstalling |
| X11 desktop | screenshot shows the XFCE panel |
| Audio | `pactl info` shows AAudio and the TCP server |
| Doctor | `modded doctor` exits 0 |
| Backup | `modded backup` creates a readable archive |
| Reset and restore | a marker file survives the round trip |
| Remove | `proot-distro list -q` is empty |

## Rules

- Do not commit tokens, passwords, SSH keys, or phone backups.
- Keep test scripts in `tests/` and use a temporary `HOME` when a test writes config.
- Run `bash tests/syntax.sh` before every commit.