# Project Cascadia: iPad mini 1 cellular (iPad2,7 / P107AP)

**English** | [Tiếng Việt](README-p107ap.vi.md)

A port of the A5 tree (`devices/a5`) to the **iPad mini 1st generation, cellular**
(`iPad2,7`, board `P107AP`, S5L8942X). The tree supports the Wi-Fi model
(`iPad2,5` / `p105ap`); this branch adds the cellular one next to it and leaves
the iPad2,5 path as it was: `./cascadia a5 ...` is still the iPad2,5,
`./cascadia p107 ...` is the iPad2,7.

Everything here comes from reading the iPad2,7's own firmware (iOS 8.4.1,
12H321) and comparing it with the iPad2,5's. No Apple file is stored in this
repository: as upstream, Apple's files are derived on your own computer from
your own IPSW.

## Status

Checked on one 32 GB iPad2,7 (iOS 8.4.1 / 12H321, EverPwnage jailbreak),
2026-12-21.

| Part | State |
|---|---|
| Boot chain for the iPad2,7 (`./cascadia p107 firmware`) | works: iBSS, iBEC (auto-go hook), Wi-Fi/Bluetooth/GPU/camera firmware all derive and pass the same checks as the iPad2,5 |
| Linux 6.12 booted from RAM, kDFU, from a Linux host | **works** |
| Touch, framebuffer, DRM node, Bluetooth, Wi-Fi (5 GHz), USB gadget network, battery | **work** |
| Linux on the iPad's own flash, 16 GiB next to iOS (32 GB SanDisk unit) | **works**: iOS keeps booting with its data; see [the 32 GB NAND notes](devices/a5/docs/research/p107-nand-32gb.md) |
| Boot without a computer (the Cascadia app on iOS) | **works** |
| Desktop (labwc) on the GPU | **works** once the GPU pack is installed (`./cascadia p107 dev gpu`); without it labwc segfaults, `WLR_RENDERER=pixman` is the fallback |
| Browser (BadWolf, WebKit, sandboxed), YouTube at 240p with `mpv` + `yt-dlp` | works, slowly: see [tools/p107-extras](devices/a5/tools/p107-extras/README.md) |
| iPad as a second monitor for a Windows PC (see below) | works over Wi-Fi (tested with a RAM boot) |
| Cameras, audio, sleep | not tested on this board |

The cellular modem is not used: it stays in reset.

## What changed against upstream

Paths are under `devices/a5/` unless they start with `.github/` or `./cascadia`.

- `./cascadia p107 <command>`: selects the board (`CASCADIA_BOARD=p107`).
- `devices/a5/dts/p107ap.dts`: `p105ap.dts` with the iPad2,7's identity.
  `apple,p105ap` stays **first** in `compatible`, so the prebuilt kernel and the
  boot scripts of the release (which match that string) take it as the mini.
- `devices/a5/dts/p107ap-nand-rw.dts`: the same, with the NAND profile.
- `scripts/build-firmware.sh`: `PLAT=p107` with the iPad2,7's keys for 12H321
  (public firmware keys, from api.ipsw.me, the iPad2,5's three checked against the
  ones upstream already has), `P107.mtprops`, the root filesystem
  `058-23932-023.dmg`. The reference hashes are the iPad2,5's only.
- `scripts/extract-h4isp-firmware.py`, `scripts/extract-sgx-firmware.py`: know the
  p107 board.
- `scripts/patch-ibec-upgrade.py`, `scripts/make-pcless.py`: accept p107.
- `scripts/p107-dtb.sh`, `scripts/nand-dtb.sh`: swap the device tree into the
  prebuilt kernel, for the RAM and for the NAND boot.
- `tools/ios-ssh.sh`: `IOS_PW=` for runs without a terminal.
- `tools/second-monitor/`: the second-monitor script and an example config.
- `tools/ci/p107-check.sh` and `.github/workflows/p107ap.yml`: the checks below.

### What the two boards share (the basis of the port)

- **iBEC / iBSS**: the iPad2,7's and the iPad2,5's iBEC (iBoot-2261.30.37) have the
  same size and differ in 80 bytes, none of them code (two version-string bytes,
  data tables, one 16-byte blob). The hook, trampoline and call-target addresses
  of the auto-go and PC-less patches therefore are the same.
- **DeviceTree**: the iPad2,7's ADT has four more nodes (`baseband`, `uart4`,
  `uart4/debug`, `usb-ehci/hsic-baseband`: the modem) and, once phandle numbers
  are normalised, 13 different properties: model, compatible, a USB product
  version, two Wi-Fi flags and product flags (baseband, GPS, hotspot, FaceTime
  bitrates). Wi-Fi, Bluetooth, touch, PMU, GPIO and the cameras are the same.
- **Firmware files**: the touch firmware (`P107.mtprops`) is byte-identical to the
  iPad2,5's `P105.mtprops` (md5 `807fdbc8816df68cf5d57a3964bd8400`); the Wi-Fi,
  Bluetooth, GPU and camera files pass the iPad2,5's hash checks unchanged.

None of this proves the hardware is identical: the ADT does not describe
everything. What was booted is what is listed as working above.

## Use (RAM boot, nothing is written to the iPad)

On a Linux host with Docker, Python 3 and `pyusb`, the iPad in jailbroken iOS on
the cable, and the iPad2,7's IPSW (`iPad2,7_8.4.1_12H321_Restore.ipsw`, Apple
still serves it):

```sh
./cascadia p107 get          # the prebuilt kernel and desktop root
./cascadia p107 firmware     # Apple's files, from your IPSW
./cascadia p107 build        # kernel + device tree + this iPad's layer
IOS_HOST=<ipad ip> ./cascadia p107 flash --kdfu
```

`flash --kdfu` runs kloader on the iPad over ssh, then press Power or Home once
when the screen goes dark. To go back to iOS: hold Power + Home for about 10 s.

The Linux root has no password; ssh logs in with the keys the build put in the
image (`~/.ssh/cascadia*.pub` on the building machine). Stage 1 copies that list
over the root's at every boot, so a key added on the iPad by hand does not stay.

## Installed on the flash: daily use

- **Start Linux**: open the Cascadia app on iOS and hold the button. No computer.
- **Back to iOS**: `reboot` in Linux (a restart always comes back in iOS). Do not
  cut the power while Linux is writing.
- **Wi-Fi**: `wifi scan`, `wifi connect SSID PASSWORD`, `wifi auto on`.
- **ssh**: over Wi-Fi, or over USB at `10.55.0.2`. The USB network is CDC-ECM,
  which Windows has no driver for.
- **Do not use the app's update button.** The releases upstream do not have the
  32 GB unit's changes and cannot read this flash.

The install here was done step by step (the ladder rungs, `nand-volume create`,
then the header write and the filling of the volume by hand over the serial
console, as the RAM image has no ssh server). `./cascadia p107 install` has not
been run end to end on this unit. Before any of it: it rewrites the partition
table and the FTL, and a failure may need a restore, which ends on iOS 9.3.5
without the jailbreak.

## iPad as a second monitor (Windows PC)

`tools/second-monitor/display.sh` runs `fbvnc` (Alpine package `fbvnc`) on the
iPad against an UltraVNC server on the PC, after switching the kernel console and
the on-screen keyboard off, and restores them on exit.

PC side, all reversible:

1. A virtual display: [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver)
   (signed), one monitor, mode 1024x768, set to **portrait** (768x1024).
2. In Windows' display settings, put that monitor **left of the main screen, tops
   aligned**. UltraVNC shares the whole desktop and `fbvnc` shows the top-left
   768x1024 part of it, which then is exactly the virtual monitor. The mouse
   goes onto the iPad by crossing the main screen's left edge.
3. UltraVNC server, `ultravnc.ini` as in `tools/second-monitor/ultravnc.ini.example`.
   `OnlyPollOnEvent=0`, or the picture only updates when the mouse moves.

Why those odd settings: `fbvnc` speaks RFB 3.3 and has no password support, so the
server must accept connections without one. That is weak. The example config
limits it to the iPad's address (`AuthHosts`) and view-only (`InputsEnabled=0`);
anyone on the LAN who takes that address can still look at that monitor. Run the
server only while you use it. UltraVNC's own "primary/secondary only" options did
not pick a single monitor in the author's test; the arrangement above does.

## Known issues

- Without `apple,p105ap` first in `compatible`, the prebuilt initramfs's
  `cascadia-board` prints `unknown` for this board.
- Kernel log on this board: `ohci-platform ... probe ... failed with error -22`,
  and `regulatory.db` / `clm_blob` not found. None stopped anything tested.
- The app of the release accepts the iPad2,5 only. `app/helper.c` and
  `app/www/index.html` here accept both; building the app needs a Mac with Xcode.
  On the tested iPad the release's `cascadia.deb` was patched by hand.
- The GPU pack is made by emulating the GPU driver's code from the kernelcache
  at fixed addresses; for the iPad2,7 they sit `0x6000` further on than for the
  iPad2,5 (`./cascadia p107 dev gpu` sets that). A wrong offset makes the
  emulator run away and eat memory: watch it the first time.
- The Wi-Fi/USB and sandbox details of the extras are in `tools/p107-extras`.
- The NAND install rewrites the iPad's partition table and flash translation
  layer. Upstream's own warning applies in full: back up first. Apple no longer
  signs iOS 8.4.1, so a restore through iTunes ends on iOS 9.3.5.
- Writing is tested on one unit of the 32 GB SanDisk package. The changes to the
  shared FTL code have not been run against the 16 GB packages again.

## Checks

`tools/ci/p107-check.sh` (run by `.github/workflows/p107ap.yml`) syntax-checks the
changed scripts, builds the two device trees, checks that `p107ap.dts` differs
from `p105ap.dts` only where intended, and swaps the iPad2,7 tree into the
release's kernel. The workflow can also derive the firmware from Apple's IPSW as a
check; it uploads nothing from that run, because the results are Apple's files.

## License

As upstream: GPL-2.0 (see `LICENSE`).
