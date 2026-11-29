# Memory map details (SDM660 / R11st 6 GB)

## Physical layout

```
0x00000000 .. 0x80000000   low 2 GB (firmware/modem reserved areas)
0x80000000 .. 0x200000000  6 GB DRAM window used by HLOS
```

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

```
described end   0x17DFA0000
physical end    0x200000000
gap             0x8020000  (~2.05 GiB)
```

Adding a HOB for `0x180000000 + 0x80000000` (leaving the 33 MB gap) hangs.

## Open questions

- Does EDK2's ArmMmuLib/PrePi only map `PcdSystemMemoryBase/Size`?
- Should `PcdSystemMemorySize` be the *span* (0x180000000 for 6 GB from
  0x80000000) or the *DRAM size*? Both interpretations were tried.
- Are `Mem6G` HOBs supported by the sdm660 `MemoryInitPeiLib` path at all?
- Does the UEFI Linux loader (boot-shim / systemd-boot) allocate kernel/initrd
  from the new range and fault on unmapped memory?
