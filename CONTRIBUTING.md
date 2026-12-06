# Contributing

Thanks for helping. This project runs on real phones, so reproducible reports and small, tested changes are more useful than large rewrites.

## Before you start

- Read `docs/ARCHITECTURE.md` to see how the installer, container, and desktop fit together.
- Open an issue for a behaviour change before writing a large patch.
- Do not include passwords, SSH keys, tokens, or personal backups in a pull request.

## Development

```bash
git checkout -b your-branch
bash tests/syntax.sh
bash tests/run.sh
shellcheck -x install.sh modded lib/*.sh scripts/*.sh
```

If you change a command, update `README.md` and `docs/TROUBLESHOOTING.md`.

If you change an install step, run it on a device when possible and paste the evidence in the pull request:

- `mu doctor`
- `mu status`
- a screenshot of the desktop
- the exit code of `mu install --yes --minimal --user test --password testpass`

## Style

- Bash with `set -Eeuo pipefail` in entry points.
- Quote variables.
- Keep comments for non-obvious constraints only.
- Prefer one readable function over many one-line wrappers.
- Do not add a dependency without a reason in the pull request.

## Commits

Use a short imperative subject. One logical change per commit.

## Pull requests

Use the template. State what you tested, on which device and Android version. If you could not test on a device, say so.