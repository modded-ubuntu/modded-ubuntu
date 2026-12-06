# Base image

The base image is the fast path for version 3.1 and later. It contains only the platform that every install needs:

- Ubuntu 26.04
- XFCE 4.20 and the XFCE goodies
- D-Bus, X11 utilities, audio utilities, Mesa tools
- TigerVNC server
- DejaVu and Noto fonts, Adwaita icons
- the `xdg-open` bridge to Termux

It does **not** contain a user, a browser, an IDE, a media player, or a theme pack. Those remain install choices.

## Build and publish

The workflow is `.github/workflows/base-image.yml`. Run it manually from GitHub Actions, or push a tag:

```bash
git tag base-26.04-xfce-1
git push origin base-26.04-xfce-1
```

It builds `linux/arm64` with Buildx and QEMU, pushes `ghcr.io/modded-ubuntu/base:26.04-xfce`, and prints the image digest. The package must be public for unauthenticated `proot-distro` pulls. If it is private, set `PD_DOCKER_AUTH` before installing.

Build locally with Buildx:

```bash
docker buildx build \
  --platform linux/arm64 \
  -f docker/base.Dockerfile \
  -t ghcr.io/modded-ubuntu/base:26.04-xfce \
  --push .
```

## Pin the digest

The base image is published and pinned in `config/base-image`:

```
ghcr.io/modded-ubuntu/base:26.04-xfce@sha256:d48ea9e781f5ca847017520d508493f6b72a81477ad45ebff16ceef198716a05
```

To refresh the pin after a rebuild:

```bash
docker buildx imagetools inspect ghcr.io/modded-ubuntu/base:26.04-xfce
```

Copy the manifest digest and replace the reference in `config/base-image`. This makes installs reproducible and protects users from a moving tag.

## Test the base

On a phone with Termux:

```bash
git clone https://github.com/modded-ubuntu/modded-ubuntu.git
cd modded-ubuntu
bash install.sh --mode base --yes --user yourname --password 'your password'
mu doctor
mu start
```

`--mode base` uses `config/base-image`, or `--base-image REF` if you pass one. The image is public. If the pull fails, check that the GHCR package is still public.

## Source mode

`--mode source` installs the official `ubuntu:26.04` image and runs the full bootstrap. It is slower, needs the Ubuntu mirror, and is the transparent path for custom builds or when the GHCR image is unavailable.

## Security

- The Dockerfile is the source of truth.
- The workflow publishes provenance and an SBOM.
- `config/base-image` should be pinned by digest.
- `--mode source` remains available for users who do not want a prebuilt image.