# Migrating from 2.x

Version 3 uses a new container name and a new command set. The old `distro/` scripts are gone.

## 1. Back up the old container

From Termux:

```bash
proot-distro list
proot-distro backup ubuntu --output ~/ubuntu-v2-backup.tar.xz
```

Copy anything important out of `/home/yourname` first. A backup is not a substitute for a copy of your documents.

## 2. Remove the old install

```bash
cd modded-ubuntu
git pull
bash remove.sh
```

`remove.sh` is now a wrapper around `modded remove`. If the old version is still present, run the old removal path once, then delete `$PREFIX/bin/ubuntu`.

## 3. Install version 3

```bash
git pull
bash install.sh --yes --user yourname
```

Use `--minimal` for a smaller install, or pass `--apps firefox,chromium` to add applications.

## 4. Copy data from the old backup

The v2 backup is a tar archive of the old rootfs. You can inspect it without restoring it over the new container:

```bash
mkdir -p ~/v2-root
tar -xJf ~/ubuntu-v2-backup.tar.xz -C ~/v2-root
```

Copy only the files you need into the new container:

```bash
proot-distro copy -r ~/v2-root/home/yourname/Documents ubuntu:/home/yourname/Documents
```

Adjust the path inside the archive. Do not copy `/etc`, `/usr`, or `/var` from the old rootfs.

## 5. Check the new install

```bash
modded doctor
modded start
```

## What changed

- `ubuntu` is still the container name, but v3 creates a fresh rootfs from `ubuntu:26.04`.
- `vncstart` and `vncstop` are replaced by `modded start` and `modded stop`.
- `gui.sh` and `user.sh` are replaced by `install.sh` and `bootstrap.sh`.
- `remove.sh` is a compatibility wrapper.
- The old `distro/` helpers were removed. Use `modded apps install` instead.

## Rolling back

Keep the v2 backup and the old repository checkout until the new desktop works for you. Rolling back means restoring the v2 container and checking out the 2.1.0 tag.