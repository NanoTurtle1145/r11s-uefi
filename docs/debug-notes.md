# Debug notes

## Status: Resolved (2026-12-22)

- Real ABL DRAM ceiling on R11st is **`0x1FD8C0000`** (top 39.25 MiB `0x1FD8C0000..0x200000000` is Qualcomm reserved).
- Attempts A/B overshot to `0x200000000`; Attempt C had a hex arithmetic error (`0x17DFA0000 + 0x80260000 = 0x1FE200000`, overshooting `0x1FD8C0000` by 9.25 MiB).
- Because arm64 Linux `early_pgtable_alloc()` allocates top-down, any UEFI memory map extending past `0x1FD8C0000` causes a silent hang right after `systemd-boot`.
- Verified fix (`edk2-msm` commit `6ea4ba8b86`): keep default `PcdSystemMemorySize` and add a `Mem6G` entry `{"RAM Partition", 0xD0000000, 0x12D800000, Mem6G, ...}` ending at 2 MiB-aligned `0x1FD800000` (768 KiB below the `0x1FD8C0000` ceiling).
- Hardware verification on R11st: `BOOT_MODE=UEFI`, `MemTotal: 5501920 kB` (`5.2 GiB`), `/proc/iomem` top segment `ff700000-1fd7fffff`.

## What we observed (historical)

- UEFI logo + systemd-boot menu appear
- after the 1 s timeout the screen stays black; no kernel console output
- the same ESP contents + same kernel boot fine when the firmware does **not**
  add the extra memory HOB
- the same kernel boots with 5.68 GB through the Android boot path

## What would help

1. A UEFI **DEBUG** build with serial console — the R11st has no exposed UART
   pads, but edk2-msm's LinuxLoader/BootShim can be configured to keep the
   framebuffer console; a debug build would print the memory map and the
   failing allocation.
2. Comparing with another 6 GB sdm660/sdm845 device that works under UEFI.
3. Checking whether `PlatformMemoryMapLib` for sdm660 really is used by
   `MemoryInitPeiLib` on this platform, or whether a device-specific
   `PlatformMemoryMapLib` (like most OPPO/Xiaomi devices have) is needed.

## Reproduce

```sh
git clone https://github.com/NanoTurtle1145/edk2-msm
cd edk2-msm
git am /path/to/patches/*.patch
# add a Mem6G HOB in
#   Silicon/Qualcomm/sdm660/Library/PlatformMemoryMapLib/PlatformMemoryMapLib.c
# or set PcdSystemMemorySize in Platform/OPPO/sdm660/r11s.dsc
./build.sh --device r11s
# test safely without modifying p21:
fastboot boot boot-r11s.img
# flash permanently to p21:
fastboot flash boot boot-r11s.img   # or TWRP dd
```

Failed experiments are recorded as commit messages in the fork history.
