# OPPO R11st — UEFI (edk2-msm) port

Status: **boots Linux via UEFI with full ~5.5 GB RAM (`MemTotal: 5501920 kB`, verified on hardware).**

This repository collects the UEFI work for the OPPO R11st (SM660 / SDM660,
6 GB RAM): patches, CI, boot images and a detailed write-up of the memory-map
problem so others can help.

## Hardware

| | |
|---|---|
| Device | OPPO R11st (R11s series, not PBEM00) |
| SoC | Snapdragon 660 (SDM660) + PM660/PM660L |
| RAM | 6 GB |
| Storage | UFS, `userdata` p69 shared by Debian/Arch |
| Boot | ABL → boot partition p21 |

## Current state

Working firmware image: [Release v0.2.0-6gb](https://github.com/NanoTurtle1145/r11s-uefi/releases/tag/v0.2.0-6gb) asset `boot-r11s-6gb.img` (3,287,040 bytes, SHA256 `9eafb5b4f6fac16d973316329c6cf6964270906a026df1f2cf3516b25f075f93`).

```sh
# non-destructive test first (single boot, does not modify p21):
fastboot boot boot-r11s-6gb.img
# permanent install to boot partition (p21):
fastboot flash boot boot-r11s-6gb.img
```

```
ABL -> p21 UEFI -> systemd-boot (ESP p22, timeout 1 s)
    -> kernel + sdm660-oppo-r11s.dtb + initramfs menu
    -> Debian (/) or Arch (/roots/arch)
```

- UEFI firmware boots, display works, systemd-boot works
- Linux boots and Plasma runs
- **Full 6 GB RAM exposed** (`MemTotal: 5501920 kB`, `/proc/iomem` top segment `ff700000-1fd7fffff`)

## Root cause & fix for 6 GB

The real ABL DRAM map on R11st ends at **`0x1FD8C0000`** (not `0x200000000`):

```
0x80000000 .. 0x100000000   2.00 GiB
0x100000000 .. 0x1FD8C0000  3.96 GiB   (top 39.25 MiB 0x1FD8C0000..0x200000000 is reserved)
```

Earlier attempts overshot `0x1FD8C0000` (Attempt A/B ended at `0x200000000`;
Attempt C miscalculated `0x17DFA0000 + 0x80260000 = 0x1FE200000`), causing Linux
`early_pgtable_alloc()` to allocate top-down into the Qualcomm reserved region
and hang silently right after `systemd-boot`.

Keeping the default `PcdSystemMemorySize` and adding a single `Mem6G` entry
aligned to 2 MiB (`0xD0000000 + 0x12D800000 = 0x1FD800000`, 768 KiB below
`0x1FD8C0000`) resolves the hang and exposes full usable RAM (`5501920 kB`).

## Patches

`patches/` (diffs against `edk2-porting/edk2-msm` master):

| Patch | Purpose |
|---|---|
| `r11s.dsc.patch` | disable `ENABLE_SIMPLE_INIT` (SimpleInit crashes on this board) |
| `sdm660.fdf.patch` | don't embed `SimpleInitMain.inf` |
| `MsPlatformDevicesLib.c.patch` | skip `SetupAPSSCpuPerfLevels()` (PSCI perf level returns invalid parameter and the exception handler crashes) |
| `PlatformMemoryMapLib.c.patch` | add `Mem6G` entry `0xD0000000 + 0x12D800000 = 0x1FD800000` (full 6 GB) |

## Build

This repo is a fork of [edk2-msm](https://github.com/edk2-porting/edk2-msm)
with the patches applied; `workflow/main.yml` builds `r11s` on GitHub Actions
and uploads `boot-r11s.img`.

CI notes:
- Ubuntu GCC 15 defaults to C23 and breaks EDK2 BaseTools (Pccts); the workflow
  wraps `cc`/`gcc` with `-std=gnu11`.
- Only the r11s device is built.

## ESP layout (p22, FAT32)

```
/EFI/BOOT/BOOTAA64.EFI      systemd-boot
/loader/loader.conf         default r11s, timeout 1, editor no
/loader/entries/r11s.conf   devicetree + linux + initrd + cmdline
/r11s/Image                 kernel built with CONFIG_EFI_STUB=y
/r11s/initrd.img            r11s-dualboot volume-key menu
/r11s/r11s.dtb              sdm660-oppo-r11s.dtb
```

`r11s.conf`:

```
title R11S Linux (Debian/Arch menu)
devicetree /r11s/r11s.dtb
linux /r11s/Image
initrd /r11s/initrd.img
options console=tty0 console=ttyMSM0,115200n8 earlycon=msm_serial_dm,0xc170000 \
  loglevel=7 panic=10 fbcon=rotate:2 log_buf_len=8M \
  video=efifb:off video=simplefb:off
```

The `devicetree` line is mandatory: arm64 Linux needs a DTB and systemd-boot
does not pass one otherwise (kernel hangs with no output).

## Related repositories

- [r11s-kernel](https://github.com/NanoTurtle1145/r11s-kernel) — mainline kernel (full [hardware support matrix](https://github.com/NanoTurtle1145/r11s-kernel#hardware-support))
- [r11s-dualboot](https://github.com/NanoTurtle1145/r11s-dualboot) — boot menu,
  switch app, ESP tooling
- [r11s-rootfs](https://github.com/NanoTurtle1145/r11s-rootfs) — rootfs setup
