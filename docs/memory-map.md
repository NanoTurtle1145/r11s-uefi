# Memory map details (SDM660 / R11st 6 GB)

## Physical layout

```
0x00000000 .. 0x80000000   low 2 GB (firmware/modem reserved areas)
0x80000000 .. 0x1FD8C0000  real ABL DRAM window (top 39.25 MiB 0x1FD8C0000..0x200000000 reserved)
```

Android boot path reports `MemTotal: 5684864 kB` (~5.42 GiB usable).
Fixed UEFI path (`0xD0000000 + 0x12D800000 = 0x1FD800000`) reports `MemTotal: 5501920 kB` (~5.25 GiB usable).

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

## Resolution (verified on R11st)

- `MemoryInitPeiLib.c` maps every active `gDeviceMemoryDescriptorEx[]` entry directly into `ArmConfigureMmu()`, so `PcdSystemMemorySize` does not need to be overridden above 4 GiB.
- Adding `{"RAM Partition", 0xD0000000, 0x12D800000, Mem6G, ...}` (2 MiB-aligned end `0x1FD800000`, 768 KiB below `0x1FD8C0000`) boots Linux cleanly via `systemd-boot` with `MemTotal: 5501920 kB` (`ff700000-1fd7fffff : System RAM`).
