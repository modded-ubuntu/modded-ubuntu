# Security policy

## Supported versions

| Version | Supported |
|---|---|
| 3.x | Yes |
| 2.x | No |

## Reporting a vulnerability

Open a private security advisory on GitHub:

https://github.com/modded-ubuntu/modded-ubuntu/security/advisories/new

Do not open a public issue for a vulnerability. Include the version, the affected command, reproduction steps, and the impact.

## Security model

Modded Ubuntu is a PRoot environment. PRoot is not a security boundary. It fakes system calls in user space and shares the Android kernel. The Ubuntu user has passwordless sudo inside the container. Browser sandboxes are adjusted so browsers start under PRoot. Do not treat the container as a sandbox for untrusted code.

VNC listens on localhost by default. `--lan` is opt-in and should be used with a strong password. Termux:X11 uses a Unix socket inside Termux's private `$TMPDIR`.

The installer verifies theme and wallpaper downloads with SHA-256 and does not pipe remote scripts into a shell.