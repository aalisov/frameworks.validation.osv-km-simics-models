# KM DFD on Simics (Phase 1–2)

Functional PIO banks for KM_DFD config/observe MMIO. Module: `km-dfd/`.

| Window | Absolute PA | Size |
|--------|-------------|------|
| H2F | `0x40001000` | 4 KiB |
| LWH2F | `0x20001000` | 4 KiB |

Relative offsets match `KM_DFD/design_vds.tcl` (`0x1020`…`0x1330` on H2F, `0x1000`/`0x1010` on LWH2F). Wiring overlays the existing H2F/LWH2F stub RAMs on `bt_mem` / `phys_mem` (Secure + `NS=1<<63`).

## Build / feature CSRs (KM_DFD kit)

H2F offsets relative to `0x40001000` (VDS `0x1340`…`0x13C0`):

| Offset | Name | Access | Notes |
|--------|------|--------|-------|
| `0x340` | `f2atb_atid` | R/W | `[6:0]` ATID; reset `0x21` |
| `0x350` | `fpga_synth_date` | RO | `{year,month,day}` |
| `0x360` | `fpga_quartus_ver` | RO | `{major,minor,patch,build}` |
| `0x370` | `build_version` | RO | kit `{major,minor}` |
| `0x380` | `fpga_synth_time` | RO | `{h,m,s}` packed |
| `0x390`…`0x3c0` | `hw_features0`…`3` | RO | kit interface bake |

Simics defaults mirror current `~/git/KM_DFD/*.svh` bake.

## Phase 2 observe path

Doorbell / JTAG ack / CTI writes push **synthetic ATB** records into `f2atb_cap_*` (depth 16). SW pops via `f2atb_cap_pop`; no HPS ETF/TPIU required.

| Field | Meaning |
|-------|---------|
| `f2atb_cap_ctrl` bit0 | Capture enable (default **1**) |
| Packet `[31:28]` | `source_id` (0=jtag0, 1=jtag1, 2=lwh2f, 3=h2f, 6=cti) |
| `[27:24]` | tag |
| `[11:0]` | model tick timestamp |

Host console (Simics log level ≥2 on the device):

```text
KM DFD synth ATB source_id=N tag=T ts=0x... pkt=0x...
```

Capture log to a file from the Simics CLI, e.g. `log-setup board.km_dfd_0.dev -level 2` and session log redirect.

### Guest: `km-dfd-smoke`

```bash
/usr/local/pve-hps/bin/km-dfd-smoke.sh
# or before image rebuild:
scp …/km-dfd-smoke.sh root@GUEST:/tmp/ && bash /tmp/km-dfd-smoke.sh
```

Exit criteria: script prints `PASS` after flush → stim → pop ≥3 records → counter clear → LWH2F doorbell (`source_id=2`).

## Guest: manual `devmem2` smoke (Phase 1, verified)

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
| Smoke script | `/usr/local/pve-hps/bin/km-dfd-smoke.sh` |
| Sample cfg | `/usr/share/supersmasher/sample-dfd-regstress-km.cfg` |
| Reglist | `/usr/share/supersmasher/dfd-pio.reglist` |
| DTBO | `/usr/share/socfpga/dtbo/km-simics-dfd.dtbo` |
| Source reglist (fpga-sut) | `test_configs/km/regstress/dfd.reglist` |

Targets: `kmdfd` → `km-dfd@40001000`, `kmdfdlwh` → `km-dfd-lwh2f@20001000`.

## Notes

- Do **not** append DFD maps on top of fabric stubs — hooks must **carve/overlay** (ambiguous `bt_mem` otherwise).
- `km-simics-vsip` memsink tgt `@40000000/0x4000` overlaps H2F DFD physically; DFD-only overlay is preferred for a clean smoke.
- Plan: [KM-SIMICS-DFD-PLAN.md](./KM-SIMICS-DFD-PLAN.md)
