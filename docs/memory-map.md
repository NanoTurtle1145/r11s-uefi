# Memory map details (SDM660 / R11st 6 GB)

## Physical layout

The nominal 6 GB DRAM window is:

```
0x80000000 .. 0x200000000
```

The Android boot path's ABL-patched FDT describes memory more precisely
([#1, 2026-11-29](https://github.com/NanoTurtle1145/r11s-uefi/issues/1#issuecomment-7257283825)):

```
0x80000000  size 0x80000000  -> ends 0x100000000  (2 GiB)
0x100000000 size 0xfd8c0000  -> ends 0x1fd8c0000  (3.962 GiB)
```

The same issue reports these `/proc/iomem` System RAM ranges from Android:

```
80000000-855fffff
95200000-9f7fffff
a0000000-bfffbfff
c0000000-f67fffff
f7c00000-fecfffff
ff700000-1fd8bfff
```

The gaps between those ranges are reserved or otherwise not listed as System
RAM; do not treat the whole span between the first and last address as usable
Linux RAM.

Android boot path reports `MemTotal: 5684864 kB` (~5.42 GiB usable).
UEFI path reports `MemTotal: 3455580 kB` (~3.3 GiB usable).

## Stock sdm660 map (edk2-msm)

```
RAM Partition   0x80000000  0x01AC0000  AddMem  (HLOS low)
HLOS 1          0x81AC0000  0x03C40000  AddMem
Runtime Data    0x85700000  ...
...
DXE Heap        0xA0000000  0x2E000000  AddMem
UEFI FD         0xCE000000  0x02000000  AddMem
RAM Partition   0xD0000000  0xADFA0000  Mem4G   <-- skipped on 6 GB boards
```

`Mem4G` entries are only added when `MemoryInitPeiLib` selects `Mem = Mem4G`.
The selection comes from the FDT memory total:

```c
SIZE_MB_IN (3072, 4608, 4);   /* 3-4.5 GB  -> Mem4G  */
SIZE_MB_IN (5120, 6656, 6);   /* 5-6.5 GB  -> Mem6G  */
```

A 6 GB board reports `Mem6G`, and the sdm660 map has **no `Mem6G` entry**, so
the whole `0xD0000000..0x17DFA0000` range disappears. Tagging it `AddMem`
(our patch) restores 3.4 GB.

## Missing range

Using the stock map's described end of `0x17DFA0000`:

```
to nominal end 0x200000000:  0x82060000  (2080.375 MiB)
to FDT end 0x1FD8C0000:      0x7F920000  (2041.125 MiB)
```

Adding a HOB for `0x180000000 + 0x80000000` (leaving about 32 MiB after the
stock described end) hangs.

## Attempt C and the FDT-end discrepancy

Attempt C set `PcdSystemMemorySize = 0x17D8C0000`, a span from
`0x80000000` to the FDT end `0x1FD8C0000`, and added this HOB:

```
start 0x17DFA0000
size  0x80260000
end   0x1FE200000
```

The board again hung after systemd-boot with no kernel output. If those are
the exact reported values, the HOB end is `0x940000` bytes (9.25 MiB) **past**
the FDT memory-node end, so Attempt C was not wholly inside the FDT-described
range. A range ending exactly at `0x1FD8C0000` would instead be:

```
start 0x17DFA0000
size  0x7F920000
end   0x1FD8C0000
```

This is a proposed next experiment, not a verified fix; the earlier `iomem`
holes also mean that covering every address in the span is not automatically
safe.

## Open questions

- Does EDK2's ArmMmuLib/PrePi only map `PcdSystemMemoryBase/Size`?
- Should `PcdSystemMemorySize` be the *span* (0x180000000 for 6 GB from
  0x80000000) or the *DRAM size*? Both interpretations were tried.
- Are `Mem6G` HOBs supported by the sdm660 `MemoryInitPeiLib` path at all?
- Does the UEFI Linux loader (boot-shim / systemd-boot) allocate kernel/initrd
  from the new range and fault on unmapped memory?
