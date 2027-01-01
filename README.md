
<img width="1280" height="800" alt="image" src="https://github.com/user-attachments/assets/8eb48ba4-e957-4919-bac1-37161bd9e040" />


# SuliX

SuliX is a Fedora-based system with the COSMIC desktop. This repo holds the scripts, settings and artwork that turn Fedora's official COSMIC live ISO into the SuliX live ISO.

## Option 1: Build it

On Fedora, install the tools once:

```
sudo dnf install erofs-utils xorriso isomd5sum ImageMagick rsync python3 curl cpio rpm-build
```

Or if you're running Ubuntu/Debian, run:

```
sudo apt install -y erofs-utils xorriso isomd5sum imagemagick rsync python3 curl cpio rpm
```

Or Manjaro, CachyOS or Arch:

```
sudo pacman -S erofs-utils xorriso isomd5sum imagemagick rsync python3 curl cpio rpm-tools
```

Then run this. It needs `sudo` because it installs and removes packages inside the new system, not on your computer:

```
sudo ./scripts/build-iso.sh
```

The first run downloads Fedora's ISO (3.3 GB) and checks it against Fedora's checksum. You need about 20 GB of free disk space. The result is `work/SuliX-x86_64.v2.6.5.iso`, with its checksum in a `.sha256` file next to it. For a new release, change the number in `VERSION`: it goes into the file name, the system name and the installer.

## Option 2: Download it

Open the [latest release](https://github.com/officialsulix/sulix/releases/latest) and download the two files ending in `.part0` and `.part1`. Keep them both in your Downloads folder.

SuliX is split in two because GitHub limits the size of each file. The commands below join the parts into one ISO file and check that it isn't damaged. They are for v2.6.5.

On Linux, open a terminal and run:

```
cd ~/Downloads
cat SuliX-x86_64.v2.6.5.iso.part0 SuliX-x86_64.v2.6.5.iso.part1 > SuliX-x86_64.v2.6.5.iso
echo "c54078a8fd6fa9a365fd3e2495060703acd4e3abd8de5b34533967f3e91883fa  SuliX-x86_64.v2.6.5.iso" | sha256sum -c
```

On Windows, open Command Prompt (press Start, type `cmd`, press Enter) and run:

```
cd /d "%USERPROFILE%\Downloads"
copy /b SuliX-x86_64.v2.6.5.iso.part0+SuliX-x86_64.v2.6.5.iso.part1 SuliX-x86_64.v2.6.5.iso
certutil -hashfile SuliX-x86_64.v2.6.5.iso SHA256 | findstr /i "c54078a8fd6fa9a365fd3e2495060703acd4e3abd8de5b34533967f3e91883fa" && echo OK || echo BROKEN, download both parts again
```

It must end with `OK`. If not, download both parts again.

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
| `scripts/packages.txt` | Packages SuliX adds to Fedora's system, and the ones it removes |
| `scripts/make-boot-theme.sh` | Draws the boot screen from the pictures in `assets/boot` |
| `scripts/build-rpms.sh` | Builds the two SuliX packages, `sulix-release` and `sulix-desktop` |
| `scripts/stage-rootfs.sh` | Applies the SuliX changes to the system image |
| `scripts/check-iso.sh` | Joins ISO parts and checks the checksum, GPT/EFI and El Torito records |
| `scripts/lint-overlay.sh` | Checks the shell and Python scripts in `overlay/` and `scripts/` |
| `overlay/` | Files that go into the `sulix-desktop` package as they are |
| `packaging/` | SuliX's name and version, the settings it puts over Fedora's, and how the packages are made |
| `live/` | Files only the live system needs |
| `assets/` | Original artwork |
| `work/` | Downloads and build output, not stored in git except for the two checksum files |

## Wallpapers, icons and font

- The font for menus, windows and apps is [Inter](https://rsms.me/inter/) by Rasmus Andersson, licensed under the SIL Open Font License 1.1. It is set in `overlay/usr/share/cosmic/com.system76.CosmicTk/v1/interface_font`. People can pick another one in COSMIC Settings. The terminal keeps Noto Sans Mono.
- `overlay/usr/share/sulix/theme/pool-dark.txt` and `pool-light.txt` list the wallpapers for dark and light mode. When someone switches mode, SuliX goes to the first wallpaper in that mode's list, unless the current one is already in it or is their own picture.
- The first wallpaper on a new system is set in the two `CosmicBackground/v1/all` files (in `overlay/` and `packaging/defaults/`). Keep it the same as the first line of `pool-dark.txt`.
- The login screen reads its wallpaper from `overlay/etc/skel/.local/state/cosmic/com.system76.CosmicBackground/v1/wallpapers` until the first login. COSMIC looks it up by screen name, so the file lists the common ones. Use the same picture there too.
- The icons are [Universe - Blue](https://github.com/pop-os/cosmic-theme-bundles) by Seth Storm Rosenaa for System76, licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).

## Updates

SuliX computers get Fedora's updates, and SuliX's own from `https://officialsulix.github.io/sulix/updates/`. To send one out, change the number in `VERSION` on `main`. GitHub then builds the two SuliX packages, signs them with the secret `SULIX_SIGNING_KEY` and puts them there (Actions > Send out updates). Everyone with SuliX sees it as a normal update, without reinstalling.

An update changes SuliX's own files: name, wallpapers, icons, boot screens and the welcome window. It doesn't add or remove the apps in `scripts/packages.txt`, and doesn't change settings people already have. Those come with a new ISO.

## Welcome window

`overlay/usr/bin/sulix-welcome` opens the first time someone logs in to an installed SuliX. The apps it offers are in the list `APPS` and come from [Flathub](https://flathub.org/). The links are in `LINKS`. The indigo colour of dark and light mode is in the `CosmicTheme` folders in `overlay/etc/skel/.config/cosmic`, made with `cosmic-settings appearance import` from the two files in `packaging/theme`. Keep `frosted_panel` off: with round corners it can crash the top bar and dock in a loop that fills the memory ([COSMIC bug](https://github.com/pop-os/cosmic-panel/issues/700)).

## Fastfetch

- The logo is `overlay/usr/share/important/fastfetch/sulix-fastfetch`. It is made of text characters, so you can change it in a text editor.

- <img width="1280" height="800" alt="114fb8e2fbc6b35db1a697e696a1f1c3_desktop-terminal" src="https://github.com/user-attachments/assets/5ed93d07-f446-4600-b87a-3a3194c40c3e" />

- `overlay/etc/xdg/fastfetch/config.jsonc` points fastfetch at it for every user. New users also get the `fastfetch` and `clff` (clear, then fastfetch) aliases in `.bashrc`, and fastfetch runs when they open a terminal.

## Helper commands

The scripts in `overlay/usr/bin/` are small commands for an installed SuliX system. Full details are in `overlay/usr/share/sulix/helpers/README.md` and `overlay/usr/share/sulix/nvidia/README.md`.

| Command | What it does |
| --- | --- |
| `sulix-nvidia` | NVIDIA driver: `status`, `install`, `remove`, `secureboot`, `wayland` |
| `sulix-update` | Timeshift snapshot, then RPM and Flatpak updates, plus a reboot check |
| `sulix-snapshot` | Timeshift wrapper: `take`, `list`, `restore` |
| `sulix-info` / `sulix-doctor` | System report: hardware, disk, driver, Secure Boot, failed services |
| `sulix-theme` | Switch COSMIC light/dark mode and wallpaper together, or cycle a pool |
| `sulix-backup` / `sulix-persist` | Save and restore settings and dotfiles, or carry them on a USB stick |
| `sulix-prime` | Hybrid GPU offload: `status`, `run CMD`, `enable`, `disable` |
| `sulix-firstboot` | Post-install checklist with the exact commands for the next steps |
| `sulix-grub-theme` | Build a GRUB boot menu theme from a SuliX background |

For NVIDIA, `sudo sulix-nvidia install` enables RPM Fusion, installs `akmod-nvidia`, enrolls the Secure Boot key if needed and sets up `nvidia-drm` modesetting for COSMIC. Shortcuts: `sulix-nvidia-{status,install,remove,secureboot}`.

## Readme on the live desktop

`live/usr/share/sulix/readme.txt` appears as `readme.txt` on the desktop of the live system, not on an installed one. When you add an app to `scripts/packages.txt`, add it there too.

## Options

- `sudo SRC=/path/to/squashfs.img ./scripts/build-iso.sh` builds from a system image you changed yourself instead of Fedora's.
- `sudo COMPRESS=lz4hc,9 ./scripts/build-iso.sh` makes a larger ISO that is quicker to read.
