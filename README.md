# OPPO R11st — UEFI (edk2-msm) port

Status: **boots Linux at 3.4 GB RAM; 6 GB memory map is still unsolved.**

This repository collects the UEFI work for the OPPO R11st (SM660 / SDM660,
6 GB RAM): patches, CI, boot images and a detailed write-up of the memory-map
problem so others can help.

## Hardware

| | |
|---|---|
| Device | OPPO R11st (R11s 系列, not R11st) |
| SoC | Snapdragon 660 (SDM660) + PM660/PM660L |
| RAM | 6 GB |
| Storage | UFS, `userdata` p69 shared by Debian/Arch |
| Boot | ABL → boot partition p21 |

## Current state

Working firmware image: flash `boot-r11s.img` (release asset) to `boot` (p21).

```
ABL -> p21 UEFI -> systemd-boot (ESP p22, timeout 1 s)
    -> kernel + sdm660-oppo-r11s.dtb + initramfs menu
    -> Debian (/) or Arch (/roots/arch)
```

- UEFI firmware boots, display works, systemd-boot works
- Linux boots and Plasma runs
- **RAM is limited to ~3.4 GB** (`MemTotal: 3455580 kB`)

The same kernel boots with **5.68 GB** through the normal Android boot-image
path, so the RAM limit is a firmware memory-map problem.

## Why the 6 GB map fails

The device has 6 GB at physical `0x80000000 .. 0x200000000`. The stock
sdm660 memory map in edk2-msm only describes up to `0x17DFA0000`:

```
{"RAM Partition", 0xD0000000, 0xADFA0000, Mem4G, ...}   /* ends 0x17DFA0000 */
```

`Mem4G` is skipped on 6 GB boards, so nothing above `0xD0000000` is added and
Linux only gets the low ~1.1 GB. Changing the tag to `AddMem` (patch 4) gives
the current 3.4 GB.

Attempts to expose the missing high memory hang right after systemd-boot
(no kernel output at all):

| Attempt | Change | Result |
|---|---|---|
| A | `PcdSystemMemorySize = 0x180000000` + new HOB `0x180000000/0x80000000` (`Mem6G`) | hang |
| B | keep default `PcdSystemMemorySize` + new HOB `0x180000000/0x80000000` | hang |
| C | `PcdSystemMemorySize = 0x17D8C0000` + HOB `0x17DFA0000/0x80260000` | hang |

The Android FDT and `/proc/iomem` map, including a 9.25 MiB discrepancy between
Attempt C's HOB end and the FDT memory-node end, are recorded in
[docs/memory-map.md](docs/memory-map.md).

Control experiments:

- same kernel + old UEFI (no new HOB) → boots, 3.45 GB
- same kernel + Android boot image → boots, 5.68 GB
- new HOB + either kernel → hang

**Hypothesis:** EDK2 only maps the memory covered by
`PcdSystemMemoryBase/Size` in its page tables; a HOB entry outside that range
makes DXE allocate (or the UEFI Linux loader place the kernel/initrd) in
unmapped RAM, so the machine dies before the kernel can print anything.

Things worth checking by someone with more edk2-msm experience:

1. How `PcdSystemMemorySize` is supposed to describe a board whose DRAM spans
   more than 4 GB (other sdm660/sdm845 6 GB devices in edk2-msm?)
2. Whether `MemoryInitPeiLib` / `PrePi` / `ArmPlatformLib` needs the full span
   at build time, and whether `Mem6G` HOB entries are ever used on sdm660
3. Whether the correct fix is a 6 GB-aware `PlatformMemoryMapLib` for r11s
   (device-specific library) instead of the shared sdm660 one
4. Whether a UEFI **DEBUG** build + on-screen debug output (no UART is exposed)
   would show the faulting address

## Patches

`patches/` (diffs against `edk2-porting/edk2-msm` master):

| Patch | Purpose |
|---|---|
| `r11s.dsc.patch` | disable `ENABLE_SIMPLE_INIT` (SimpleInit crashes on this board) |
| `sdm660.fdf.patch` | don't embed `SimpleInitMain.inf` |
| `MsPlatformDevicesLib.c.patch` | skip `SetupAPSSCpuPerfLevels()` (PSCI perf level returns invalid parameter and the exception handler crashes) |
| `PlatformMemoryMapLib.c.patch` | `Mem4G → AddMem` for the high RAM partition (gives 3.4 GB) |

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

- [r11s-kernel](https://github.com/NanoTurtle1145/r11s-kernel) — mainline kernel
- [r11s-dualboot](https://github.com/NanoTurtle1145/r11s-dualboot) — boot menu,
  switch app, ESP tooling
- [r11s-rootfs](https://github.com/NanoTurtle1145/r11s-rootfs) — rootfs setup
