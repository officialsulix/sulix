# SuliX helper commands

All of these live in `/usr/bin/` and can be run from a terminal. They are
small, standalone scripts: nothing in SuliX has to be changed to use them.

| Command | What it does |
| --- | --- |
| `sulix-nvidia` | NVIDIA proprietary driver: `status`, `install`, `remove`, `secureboot`, `wayland` |
| `sulix-update` | Timeshift snapshot, then `dnf` and Flatpak updates, plus reboot check |
| `sulix-snapshot` | Timeshift wrapper: `take ["note"]`, `list`, `restore [ID]` |
| `sulix-info` / `sulix-doctor` | System report: hardware, disk, driver, Secure Boot, failed services, errors |
| `sulix-theme` | Switch COSMIC light/dark mode and wallpaper together, or cycle a pool |
| `sulix-wallpaper` | Pick a single SuliX wallpaper |
| `sulix-backup` | Save or restore COSMIC settings and dotfiles (`save`, `list`, `restore`) |
| `sulix-persist` | Save live-session settings to a USB stick and load them after install |
| `sulix-prime` | Hybrid GPU offload: `status`, `run CMD`, `enable`, `disable` |
| `sulix-firstboot` | Post-install checklist with the exact commands for the next steps |
| `sulix-grub-theme` | Generate a GRUB menu theme from a SuliX background picture |

Shortcuts: `sulix-nvidia-{status,install,remove,secureboot}`, `sulix-doctor`.

## Light and dark wallpaper pools

`sulix-theme` uses the same pools as `sulix-wallpaper --match-mode`, in
`/usr/share/sulix/theme/`:

- `pool-light.txt`: `bg-blu.png`, `bg-grn.png`, `bg-grnblu.png`,
  `bg-yllw.png`, `bg-yllwgrn.png`, `bg-red.png`
- `pool-dark.txt`: `bg-vlt.png`, `bg-ndg.png`, `bg-drkblu.png`, `bg-orng.png`

Switching modes keeps your current wallpaper if it is already in that mode's
pool; otherwise it picks the first wallpaper of the pool. `sulix-theme next`
cycles through the pool. Your own pictures and per-screen wallpapers are left
alone.
