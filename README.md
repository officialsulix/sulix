
<img width="1280" height="800" alt="image" src="https://github.com/user-attachments/assets/8eb48ba4-e957-4919-bac1-37161bd9e040" />


# SuliX

SuliX is a Fedora-based system with the COSMIC desktop. This repo holds the scripts, settings and artwork that turn Fedora's official COSMIC live ISO into the SuliX live ISO.

## Option 1: Build it

On Fedora, install the tools once:

```
sudo dnf install fakeroot erofs-utils xorriso isomd5sum ImageMagick rsync python3 curl cpio rpm
```

Or if you're running Ubuntu/Debian, run:

```
sudo apt install -y fakeroot erofs-utils xorriso isomd5sum imagemagick rsync python3 curl cpio rpm
```

Or Manjaro, CachyOS or Arch:

```
sudo pacman -S fakeroot erofs-utils xorriso isomd5sum imagemagick rsync python3 curl cpio rpm-tools
```

Then run this, without sudo:

```
./scripts/build-iso.sh
```

The first run downloads Fedora's ISO (3.3 GB) and checks it against Fedora's checksum. You need about 20 GB of free disk space. The result is `work/SuliX-x86_64.v2.5.2.iso`, with its checksum in a `.sha256` file next to it. For a new release, change the number in `VERSION`: it goes into the file name, the system name and the installer.

## Option 2: Download it

Open the [latest release](https://github.com/officialsulix/sulix/releases/latest) and download the two files ending in `.part0` and `.part1`. Keep them both in your Downloads folder.

SuliX is split in two because GitHub limits the size of each file. The commands below join the parts into one ISO file and check that it isn't damaged. They are for v2.5.2.

On Linux, open a terminal and run:

```
cd ~/Downloads
cat SuliX-x86_64.v2.5.2.iso.part0 SuliX-x86_64.v2.5.2.iso.part1 > SuliX-x86_64.v2.5.2.iso
echo "83a983f601063d74e00226b4420483e166d0064d22ea52468d2c73371789930b  SuliX-x86_64.v2.5.2.iso" | sha256sum -c
```

On Windows, open Command Prompt (press Start, type `cmd`, press Enter) and run:

```
cd /d "%USERPROFILE%\Downloads"
copy /b SuliX-x86_64.v2.5.2.iso.part0+SuliX-x86_64.v2.5.2.iso.part1 SuliX-x86_64.v2.5.2.iso
certutil -hashfile SuliX-x86_64.v2.5.2.iso SHA256 | findstr /i "83a983f601063d74e00226b4420483e166d0064d22ea52468d2c73371789930b" && echo OK || echo BROKEN, download both parts again
```

If the last line ends with `OK`, the ISO is ready. If not, download both parts again.

Then write the ISO to a USB stick (see below), or choose it as the CD/DVD of a new virtual machine.

## Put it on a USB stick

Everything on the stick is erased.

- Linux: use Fedora Media Writer ("Select .iso file").
- Windows: use Rufus, attached to each [release](https://github.com/officialsulix/sulix/releases) from v2.5.1 on. Pick the stick and the ISO, press Start, and choose **DD Image mode** if Rufus asks.

Rufus 4.16 is the unmodified official file by Pete Batard, licensed under GPLv3 ([source code](https://github.com/pbatard/rufus/tree/v4.16)).

## What is where

| Path | What it holds |
| --- | --- |
| `scripts/build-iso.sh` | Builds the ISO from start to finish |
| `scripts/fetch-base.sh` | Downloads and verifies the Fedora ISO |
| `scripts/packages.txt` | Extra Fedora packages, downloaded and checked by `fetch-packages.sh` |
| `scripts/make-boot-theme.sh` | Draws the boot screen from the pictures in `assets/boot` |
| `scripts/stage-rootfs.sh` | Applies the SuliX changes to the system image |
| `overlay/` | Files copied onto the system as they are |
| `assets/` | Original artwork |
| `work/` | Downloads and build output, not stored in git except for the two checksum files |

## Wallpapers, icons and font

- The font for menus, windows and apps is [Inter](https://rsms.me/inter/) by Rasmus Andersson, licensed under the SIL Open Font License 1.1. It is set in `overlay/usr/share/cosmic/com.system76.CosmicTk/v1/interface_font`. People can pick another one in COSMIC Settings. The terminal keeps Noto Sans Mono.
- `overlay/usr/share/sulix/theme/pool-dark.txt` and `pool-light.txt` list the wallpapers for dark and light mode. When someone switches mode, SuliX goes to the first wallpaper in that mode's list, unless the current one is already in it or is their own picture.
- The first wallpaper on a new system is set in the two `CosmicBackground/v1/all` files. Keep it the same as the first line of `pool-dark.txt`.
- The login screen reads its wallpaper from `overlay/etc/skel/.local/state/cosmic/com.system76.CosmicBackground/v1/wallpapers` until the first login. COSMIC looks it up by screen name, so the file lists the common ones. Use the same picture there too.
- The icons are [Universe - Blue](https://github.com/pop-os/cosmic-theme-bundles) by Seth Storm Rosenaa for System76, licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

## Fastfetch

- The logo is `overlay/usr/share/important/fastfetch/sulix-fastfetch`. It is made of text characters, so you can change it in a text editor.
- `overlay/etc/xdg/fastfetch/config.jsonc` points fastfetch at it for every user. New users also get the `fastfetch` and `clff` (clear, then fastfetch) aliases in `.bashrc`, and fastfetch runs when they open a terminal.

## Readme on the live desktop

`overlay/usr/share/sulix/readme.txt` appears as `readme.txt` on the desktop of the live system, not on an installed one. When you add a package to `scripts/packages.txt`, add it there too.

## Options

- `SRC=/path/to/squashfs.img ./scripts/build-iso.sh` builds from a system image you changed yourself instead of Fedora's.
- `COMPRESS=lz4hc,9 ./scripts/build-iso.sh` makes a larger ISO that is quicker to read.
