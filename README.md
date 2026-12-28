# SuliX

SuliX is a Fedora-based system with the COSMIC desktop. This repo holds the scripts, settings and artwork that turn Fedora's official COSMIC live ISO into the SuliX live ISO.

## Build it

On Fedora, install the tools once:

```
sudo dnf install fakeroot erofs-utils xorriso isomd5sum imagemagick rsync python3 curl
```

Or if you're running Ubuntu/Debian, run:

```
sudo apt install -y fakeroot erofs-utils xorriso isomd5sum imagemagick rsync python3 curl
```

Or Manjaro, CachyOS or Arch:

```
sudo pacman -s fakeroot erofs-utils xorriso isomd5sum imagemagick rsync python3 curl
```

Then run this, without sudo:

```
./scripts/build-iso.sh
```

The first run downloads Fedora's ISO (3.3 GB) and checks it against Fedora's checksum. You need about 20 GB of free disk space. The result is `work/SuliX-x86_64.v2.5.0.iso`, with its checksum in a `.sha256` file next to it. For a new release, change `VERSION` in `scripts/build-iso.sh`.

## Put it on a USB stick

Use Fedora Media Writer ("Select .iso file"). Everything on the stick is erased.

## What is where

| Path | What it holds |
| --- | --- |
| `scripts/build-iso.sh` | Builds the ISO from start to finish |
| `scripts/fetch-base.sh` | Downloads and verifies the Fedora ISO |
| `scripts/stage-rootfs.sh` | Applies the SuliX changes to the system image |
| `overlay/` | Files copied onto the system as they are |
| `assets/` | Original artwork |
| `work/` | Downloads and build output, not stored in git except for the two checksum files |

## Options

- `SRC=/path/to/squashfs.img ./scripts/build-iso.sh` builds from a system image you changed yourself instead of Fedora's.
- `COMPRESS=lz4hc,9 ./scripts/build-iso.sh` makes a larger ISO that is quicker to read.
