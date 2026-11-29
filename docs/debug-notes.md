# Debug notes

## What we observe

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
fastboot flash boot boot-r11s.img   # or TWRP dd
```

Failed experiments are recorded as commit messages in the fork history.
