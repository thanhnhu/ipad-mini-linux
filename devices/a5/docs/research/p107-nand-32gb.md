# iPad2,7 (P107AP) 32 GB: NAND findings and plan

Status 2026-12-21: **Linux is installed on this iPad's flash (16 GiB next to iOS)
and boots from the Cascadia app.** Sections 1 to 4 are the record of how it got
there; where they say writing is unsupported, section D supersedes them.
Everything comes from one iPad2,7, 32 GB, iOS 8.4.1 (12H321), EverPwnage jailbreak.

## 1. What was found

| # | Finding | How it was seen |
|---|---|---|
| 1 | The media is **32 000 000 000 bytes**. The NAND tools assume 16 GB: `tools/nand-volume/lwvm.py` `MEDIA = 16000000000`, `lwvm_validate.py` default, `nand-volume.sh` `BOUND=15854493696` | `./cascadia p107 nand-volume create` stops: `lwvm: media size 32000000000, expected 16000000000` |
| 2 | The package is **`040471P_SNDSK_19`** (SanDisk), PPN 1.5.5. `apple_ppn` reads it as **4 CAUs x 1056 blocks x 256 pages** (SLC 128), 16 KiB pages, row bits page 8 / block 11 / cau 4, 8 address bytes. The reference (16 GB, Hynix `040472P`) is 2 CAUs x 1064 blocks | `dmesg` after binding `apple-ppn` |
| 3 | `apple_ppn` **refuses `allow_write`** for this package (`not a supported one: refusing allow_write`). With the write gates off it probes as `unsupported, read-only` | same |
| 4 | The upstream read-only profile (`040471P_SNDSK_19 1056x256`, 4 banks, VFL blocks 1054/1055) does not fit: this unit has **8 banks** (`bank = cau * 2 + bus`), one VFL block (1055, SLC), 1052 superblocks of 8192 LBAs, 7 812 500 reported LBAs (section 3a). With the 4-bank profile `apple_ftl` failed: `sftl: no usable VFL context (-5)` | read-only boot |
| 5 | The LwVM chunk is one superblock: **8192 LBAs (32 MiB)** here, 4096 on the 16 GB mini. System has 71 chunks and Data 875, which is exactly the chunk map of the header. The **backup header is at the last LBA of chunk 0, LBA 8191**, and it is identical to LBA 0 (checked from iOS and through Linux's FTL). Nothing is missing on this iPad | LwVM header parsed with both chunk sizes |
| 6 | Unmapped runs in the FTL tree are marked `0xffffff` here (the VBA space exceeds 2^23), not `0x7fffff`. (First written down as `0x1000000`: that was `0xffffff` plus an offset) | the 30-LBA context tree in the dump: the only value past the media, 2046 runs |
| 7 | iOS refuses to write `/dev/rdisk0` while its partitions are mounted (`Resource busy`) | `dd of=/dev/rdisk0 ...` |
| 8 | RAM boot and everything else of this port works (see `README-p107ap.md`) | |

Other models in this repository: no other device writes NAND through this FTL.
The iPad 2 (k93) has PPN `010900P` / `020076P` (8 KiB pages, `020076P` has 4 CAUs):
read-only notes, "Linux on a PPN iPad 2's NAND ... not done". A10 and later use
the ANS controller (NVMe), a different mechanism. The upstream commits
`5b1bc39` and `596298e` describe the same SanDisk package on a 16 GB iPad mini 1
(issue #58): read-only profile, "writes wait for a full dump and the offline
tests on it".

## 2. Changes in this tree

Read side, tested on the iPad (read-only boot, write gates off):
- `patches/files/drivers/mtd/nand/apple/sftl.h`, `sftl_mount.c`: `SFTL_BANKS` is the
  package's bank count (`sftl_geo.banks`, 4 or 8; arrays use `SFTL_MAX_BANKS`);
  `sftl_geo_select()` takes the bank count; new profile `040471P_SNDSK_19 1056x256 x8
  banks` (one VFL block, `vfl_n = 1`); unmapped tree runs past the last superblock are
  unmapped; BTOCs of up to 16 LBAs are read (the writer's buffer stays at 2 pages).
- `sftl_lwvm.c`: the chunk is `SFTL_LBAS_PER_SB` and the backup header is the last LBA
  of chunk 0.
- `apple_ftl_main.c`, `tools/nand-volume/ppn_lwvmw.c`: pass `caus * 2` as bank count.
- `sftl_mount.c`: warnings with bank, block, page and status on a failed read.
- `tools/nand-volume/lwvmw.c`: `LBA_BACKUP` follows the superblock size;
  `nand-volume.sh`: the backup header is read at LBA 8191 on media above 24 GB.

The write side is tested on the dump only (section C); nothing of it has run on
hardware.

## 3. Plan

Each phase ends with a go / no-go. Stop at the first no-go.

### A. Read the FTL (read-only): DONE 2026-12-20

Result: `apple_ftl` mounts the unit read-only (context superblock found, tree
loaded, tens of thousands of LBAs replayed, `ftl0p0` System 576 358 LBAs and `ftl0p1`
Data 7 165 082 LBAs, as in the LwVM header). Checks against iOS's own reads of
`/dev/rdisk0s1s1` and `/dev/rdisk0s1s2`:
- LBA 0 and the backup header at LBA 8191: identical bytes.
- System: 126 of 128 sampled MiB identical in the first comparison; in a tighter one
  (iOS snapshot minutes before the Linux read) 255 of 256 4 KiB blocks of MiB 0
  identical, the one that differs is HFS metadata iOS rewrites while it runs (iOS
  alone changes 8 bytes of MiB 0 and ~30 000 bytes of MiB 6 within minutes).
- The whole System partition read through Linux: no I/O error. 64 spread 4 MiB
  regions of Data: no I/O error; 8 of them compared byte for byte with iOS: identical.
- Not covered: the whole of Data, bad-block handling beyond what these reads touched,
  and any state where iOS has unflushed writes (Linux then sees the older media).

The read path is therefore believed correct for this unit. That says nothing about the
write path.

### B. Full dump: DONE 2026-12-21

All 8 banks x 1056 blocks (35.6 GB raw with status sidecars), and SLC-row reads of
blocks 1052 to 1055 (`slc/`), taken from the RAM image with the write gates off and
streamed over USB to another machine. Every file matched in size and sha256; no
page read failed. Status bytes in the MLC-row dump: `0x40` 842 972, `0x49`
(erased) 1 307 490, `0x45` (retired, whole blocks, 47) 12 032, `0x61` 2 242, the
last only in blocks 1052 to 1055, which read as `0x40`/`0x49` in SLC rows.
`nandctl` was extended for this (`dumpslc`, CAU 0 to 3). About 13 minutes per bank.

The method as first planned: `nandctl dump BUS CE CAU BLK N F` per CAU, raw with the status sidecar
(~35 GB, PIO about 14 MB/s, roughly an hour). Stream to a machine with the space
(a 16 GB free disk is not enough). Take it with iOS not running (Linux RAM image,
write gates off).

### C. Offline write path: DONE 2026-12-21 (on the dump only)

Changes: the "no mapping" VBA is per package (`0xffffff`; `0x7fffff` is VBA
sb 1023 here); BTOCs take as many pages as their entries need, the writer up to
3 (12 LBAs, the most iOS was seen to use); `lwvm.py` takes the geometry from the
header's media size (32 MiB chunks, 953 of them, highest end 31 708 962 816,
which is where this unit's Data ends); `lwvm_validate.py` also knows the p107
12H321 kernelcache (the LwVM code is `0x6000` further on); `apple_ppn.c` allows
writing for the 4-CAU `040471P_SNDSK_19` with this geometry.

Results, on the full dump (`NANDTEST_GEO=1056,256,128,8`): read 36/36, write
60/60 (incl. 20 reclaims by hand: what the test wrote reads back, a sample of all
other LBAs is byte for byte the dump's), program/erase faults 55/55, recover 9/9,
rungs 3 to 7 pass, LwVM header write `--lwvm` 6/6 (System/Data header to one with
a 16 GiB Linux volume and back). iOS's own LwVM check accepts the stock header and
plans with 4, 8 and 16 GiB, and refuses Data 4 KiB past the bound.

Not covered: a volume filled to where reclaim starts by itself, how iOS's FTL
takes a context Linux wrote on this unit, and the PPN program/erase commands
themselves on 4 CAUs.

The plan was:

Port `tools/nand-offline/nandtest.c` to the 8-bank layout; run read, write, fault,
recover and LwVM tests on the dump, as upstream did for `030800P`. Also needed for
32 GB: `lwvm.py` / `lwvm_validate.py` / `nand-volume.sh` media size and bound,
the HFS shrink arithmetic, the write gate in `apple_ppn.c`
(`p->geo.supported`) for this package, and the backup-header case above.

Exit: all offline tests pass on the real dump, with the same cases upstream runs.

### D. Write on the iPad: DONE 2026-12-21

In order, iOS booted and checked in between: rungs 3, 4, 5 (undone again), rung 6
(iOS booted on a Linux context, wrote its own next one, check clean), rung 7 (a
reclaim by Linux, left on the media); `nand-volume create 16G` (Data shrunk to
2 970 778 blocks, clean after a restart; header written from Linux, both copies
equal the plan; iOS booted, `fsck_hfs` clean); ext4 on `ftl0p2` with the
release's desktop root; boot from flash; the app. No FTL or I/O error seen.

Two things found on the way: the rung modules did not select a package profile
(they failed at mount, before writing), and the release app's web page accepts
only the iPad2,5.

The plan was:


Only after C and a fresh backup. This is the one step that can leave iOS
unbootable; recovery is an iTunes restore in DFU, which ends on iOS 9.3.5 (Apple
no longer signs 8.4.1). The first real write is the LwVM header (`create`), as in
upstream's plan (`p105-nand-volume-plan.md`).

## 3a. Phase A progress (read-only, 2026-12-20)

Raw device parameters (`nandctl params BUS 0`, both buses identical): `PPN Device
Info`, **4 CAUs** per CE (+0x10), cau address bits 4 (+0x14), **1056 blocks/CAU**
(+0x18 = 0x420), block bits 11, 256 MLC pages, 128 SLC pages, page address bits 8,
page 0x4040 bytes, firmware `040471P_SNDSK_19` on both buses (1 CE per bus).
So **8 banks**, `bank = cau * 2 + bus`, against the reference's 4.

The VFL context blocks are SLC: set bit 23 in the row address
(`ROW = page | block << 8 | cau << 19 | 1 << 23`). The page metadata is 16 bytes at
+1024 of the raw page (unit 0).

**Block 1055** (the only VFL context block), bank 0 = bus 0 CAU 0:
- The VFL log is there: pages 0 to 60 have metadata `20 ...` (the spec's VFL context
  page: byte 0 `0x20`, bytes 1-2 the section, bytes 4-7 `~position`); page 61 on is
  erased. Sections are `0xffff` (header) and **0 to 7**: eight bank tables, where the
  reference has 0 to 3. The same log is in banks 0 to 3 (CAU 0 and CAU 1 of both
  buses); block 1055 is blank in banks 4 to 7.
- The latest header page (page 60), data: `+0` `0xffffffff`; `+4` `0x00773594` =
  **7 812 500** reported LBAs (32 GB / 4096); `+8` `0x100000`; `+12` and `+14`
  `0x041c` = **1052 superblocks**; at `+0x100` eight pairs `(u16 0x041f, u16 bank)`
  for bank 0 to 7, so the context copies are all in block 0x41f = 1055 (the reference
  has two blocks, 0x426 and 0x427, four banks each); at `+0x200 + 32n` the log
  positions of bank tables 0 to 7 (`0x29, 0x2b, 0x2d, 0x2f, 0x31, 0x33, 0x35, 0x27`).

**Block 1054** holds the NAND boot blocks (`nepo`, random-looking metadata) and
special blocks whose metadata is `30 00 xx c1` (`0xc101` signature, `0xc104`,
`0xc105`), as blocks 1055 and 1057 to 1061 do on the reference. Blocks 1040 to 1053
of banks 0 and 4 hold FTL data pages.

So this unit's VFL is the reference format with **8 banks**, a single context block
(1055) instead of the two (1054 and 1055) of the upstream profile's `vfl_a`/`vfl_b`,
1052 superblocks of `8 * 256 * 4 = 8192` LBAs and 7 812 500 reported LBAs. The 4-bank
profile cannot find that context, which is why it fails with
`no usable VFL context (-5)`.

What the Linux FTL has to change (read side first; `sftl_mount.c`, `sftl.h`):
`SFTL_BANKS` (fixed 4) becomes the device's bank count (8) in the shape and bank
arrays (`usage[]`, `shape[].bank[]`, `positions[]`, the VPN math, `lbas_per_sb`); the
profile gets one VFL block (1055) and the copies list is read from the header;
`sftl_load_vfl` reads bank tables 0 to 7; the superblock count (1052) comes from the
header (already supported). The write side (`sftl_write.c`) assumes 4 banks in many
places and stays disabled.

iOS's own code (iBEC, `build/firmware/iBEC.dec`, base `0x9ff00000`, Thumb-2): it
contains the whole stack with assertion strings, e.g. `mcxt.dev.num_of_banks <=
PPNVFL_MAX_SUPPORTED_BANKS` (string `0x9ff401a5`), `total_cxt_blocks ==
mcxt.r_gen.num_of_vfl_blocks` (`0x9ff3fbb0`), `_readVFLCxtPage` (`0x9ff3fce1`),
`_findOnNANDCxt` (`0x9ff3fec7`), `_ppnvflInit` (`0x9ff40199`), `_ppnvflOpen`
(`0x9ff3faed`), `sftl_init` (`0x9ff40b67`), `vba < (pages_per_sublk *
blocks_per_cau * lbas_per_page)` (`0x9ff3f94a`). The generic code uses
`num_of_banks`, so iOS does handle other bank counts. REA's Ghidra provider on a
Windows host refuses raw ARM binaries (it accepts PE/DOS/6502 only). On Linux it
works: `tools/rea/` has a Dockerfile (Ghidra 12.2 with a decompiler built for
arm64, REA 6.9.0) and the command; one `rea decompile` of the iBEC takes ~50 s and
gave readable pseudocode for a Thumb function in the test. Capstone (`work/venv`,
`CS_MODE_THUMB`) remains the cross-check.

REA export of the whole iBEC (2026-12-20): `rea decompile-all` took 84 s,
1193 functions, 0 failed (the output is Apple-derived: keep it out of the repo). The strings are reached through literal
pools, so grep for a string finds nothing: map the string's address to the
function that holds its pool (what was done here). Function map (names are the
assertion/log strings of that function):

| Function | What it is (from its strings) |
|---|---|
| `0x9ff29558` | `_ppnvflInit`: reads the bank count, `blocks_per_cau`, `pages`, sets up the VFL geometry; asserts `num_of_banks <= PPNVFL_MAX_SUPPORTED_BANKS` |
| `0x9ff297ac` | `_ppnvflOpen`, `_findOnNANDCxt`, `_readVFLCxtPage`: finds the VFL context copies (loops over every bank, pages marked `0x20`), checks `total_cxt_blocks == num_of_vfl_blocks`, `FTLSuBlks > VFLSuBlks` |
| `0x9ff2b5cc` | `_convertVpnToBankBlockPage`, `_getVbnPhysicalBank`: VPN to (bank, block, page) with the bank count from the device |
| `0x9ff2ab3c` | `_ppnvflReadSpansAdd` (`vba < pages_per_sublk * blocks_per_cau * lbas_per_page`) |
| `0x9ff2a9c0` | `_ppnvflGetDeviceInfo` |
| `0x9ff27fc0`, `0x9ff287ec` | `_ppnfpartReadSpecialBlock`, special blocks (`PPNFPart.c`) |
| `0x9ff2e29c` | `sftl_init` |
| `0x9ff2d204` | context load: "context-stored FTL superblocks doesn't match current" |
| `0x9ff327ac` | `WhimoryBoot`: signature, geometry match, FPart/VFL/FTL versions |

First read of `0x9ff297ac` (not yet understood in full): the search for the context
iterates `bank = 0 .. num_of_banks-1` and block indexes read from the device, not
a constant 4, so iOS's VFL is bank-count generic. What is still open is how the
three `nepo` banks (0, 1, 7) and the pointer pages relate to `num_of_vfl_blocks`.

Tools for the probe: `/sbin/nandctl` and `/sbin/iosnand` are in the image but not on
the serial console's `PATH` (`/run/rescue/bin` only): call them by full path. The
controller must **not** be bound by `apple-ppn` (`hold_probe` stays `Y`) while
`nandctl` runs.

## 4. How to repeat the read-only probe

1. Build the NAND bundle for this board: `DISK=nand ./cascadia p107 build`
   (kernel built from source, NAND device tree).
2. Make the read-only variant: copy `output/staging-bundle.bin` after
   `nand-volume ram-image` and replace, with the **same length**,
   `apple_ppn.allow_write=1` -> `=0` and `apple_ftl.enable_write=1` -> `=0` in its
   device tree command line (the write gates are `0444` module parameters, they
   cannot be changed at run time).
3. Boot it with `flash --kdfu` (RAM only).
4. In Linux: `echo 0 > /sys/module/apple_ppn/parameters/hold_probe`,
   `echo 31200000.ppn > /sys/bus/platform/drivers/apple-ppn/bind`, read `dmesg`,
   then `echo 1 > /sys/module/apple_ftl/parameters/mount`.

Caution: the NAND install image has the write gates **open** and the minimal rootfs
has no `dropbear`; use the ACM serial console. With the gates open the driver
refuses this package, which is the safe outcome.
