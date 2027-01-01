# NVIDIA driver helpers for SuliX

SuliX ships with Fedora's default graphics stack. If your computer has an NVIDIA
GPU and you want the proprietary driver, these helpers do the RPM Fusion setup,
kernel module build, Secure Boot key enrollment and COSMIC/Wayland tweaks for you.

They are meant for an **installed** SuliX system. The live ISO has a read-only
system image, so packages installed there do not survive a reboot.

## Commands

| Command | What it does |
| --- | --- |
| `sulix-nvidia status` | Shows your GPU, installed packages, loaded module, Secure Boot and Wayland state |
| `sudo sulix-nvidia install` | Enables RPM Fusion, installs `akmod-nvidia`, builds the kernel module and checks Wayland |
| `sudo sulix-nvidia remove` | Removes the NVIDIA driver packages and returns to Fedora's default driver |
| `sudo sulix-nvidia secureboot` | Generates and enrolls the akmods signing key (MOK) when Secure Boot is on |
| `sudo sulix-nvidia wayland` | Enables `nvidia-drm` modesetting and `egl-gbm` for COSMIC |

Shortcuts: `sulix-nvidia-status`, `sulix-nvidia-install`,
`sulix-nvidia-remove` and `sulix-nvidia-secureboot`.

`install` also accepts:

- `--open` — use `akmod-nvidia-open` (open kernel modules, Turing and newer)
- `--cuda` — also install `xorg-x11-drv-nvidia-cuda` (`nvidia-smi`, NVENC/NVDEC)
- `--vaapi` — also install `libva-nvidia-driver` for hardware video decode
- `--yes` — skip confirmation prompts

## Typical first install

```
sulix-nvidia status
sudo sulix-nvidia install --cuda --vaapi
sudo reboot
sulix-nvidia status
```

If Secure Boot is enabled, `install` offers to enroll the local akmods key. Set a
short one-time password when asked, reboot, press a key during the blue MOK
Manager countdown, choose **Enroll MOK -> Continue -> Yes**, enter that password
and reboot again. You can run `sudo sulix-nvidia secureboot` at any time to repeat
the key enrollment.

## Notes

- Do not install `akmod-nvidia` and `akmod-nvidia-open` together; they provide
  different kernel module variants.
- Fedora's current NVIDIA packages enable `nvidia-drm` modesetting by default;
  `sulix-nvidia wayland` only writes `/etc/modprobe.d/sulix-nvidia.conf` if an
  older driver needs it.
- Hardware video decode with `libva-nvidia-driver` needs
  `LIBVA_DRIVER_NAME=nvidia` in the environment of the app that plays video.
- The helpers never disable Secure Boot and do not remove `nvidia-gpu-firmware`,
  which Fedora's default driver also uses.
