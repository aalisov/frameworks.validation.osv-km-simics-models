# KM DFD on Simics (Phase 1)

Functional PIO banks for KM_DFD config/observe MMIO. Module: `km-dfd/`.

| Window | Absolute PA | Size |
|--------|-------------|------|
| H2F | `0x40001000` | 4 KiB |
| LWH2F | `0x20001000` | 4 KiB |

Relative offsets match `KM_DFD/design_vds.tcl` (`0x1020`…`0x1330` on H2F, `0x1000`/`0x1010` on LWH2F). Wiring overlays the existing H2F/LWH2F stub RAMs on `bt_mem` / `phys_mem` (Secure + `NS=1<<63`).

## Guest: manual `devmem2` smoke (verified)

```bash
devmem2 0x40001040 w 0x1          # jtag_irq0_ack
devmem2 0x40001040 w              # expect 0x1
devmem2 0x40001060 w              # timestamp non-zero

devmem2 0x400010A0 w 0x12345678   # stm_hwevent_sel
devmem2 0x400010A0 w              # expect 0x12345678

devmem2 0x400010B0 w 0x1          # cti_trig_out
devmem2 0x400010C0 w              # CTI ts non-zero
devmem2 0x40001300 w              # cap status (valid + depth)
devmem2 0x400012F0 w              # cap data

devmem2 0x40001330 w 0x1          # cap pop
devmem2 0x400011B0 w 0xfff        # pkt cnt clear
devmem2 0x40001290 w 0xfff        # pkt_in cnt clear
devmem2 0x40001130 w              # expect 0
devmem2 0x40001210 w              # expect 0
```

## Guest: supersmasher regstress

Needs DT alias for mmap:

```bash
osvloaddtoverlay km-simics-dfd
osv-query -gv | grep km-dfd
supersmasher -c /usr/share/supersmasher/sample-dfd-regstress-km.cfg
```

| Artifact | Path |
|----------|------|
| Sample cfg | `/usr/share/supersmasher/sample-dfd-regstress-km.cfg` |
| Reglist | `/usr/share/supersmasher/dfd-pio.reglist` |
| DTBO | `/usr/share/socfpga/dtbo/km-simics-dfd.dtbo` |
| Source reglist (fpga-sut) | `test_configs/km/regstress/dfd.reglist` |

Targets: `kmdfd` → `km-dfd@40001000`, `kmdfdlwh` → `km-dfd-lwh2f@20001000`.

## Notes

- Do **not** append DFD maps on top of fabric stubs — hooks must **carve/overlay** (ambiguous `bt_mem` otherwise).
- `km-simics-vsip` memsink tgt `@40000000/0x4000` overlaps H2F DFD physically; DFD-only overlay is preferred for a clean smoke.
- Plan: [KM-SIMICS-DFD-PLAN.md](./KM-SIMICS-DFD-PLAN.md)
