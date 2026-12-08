# KM DFD PIO banks

Functional Simics model for the **KM_DFD** software-visible PIO registers
(Phase 1 config MMIO + Phase 2 synthetic ATB observe).

## Address map

| Window | Address | Size | Notes |
|--------|---------|------|-------|
| H2F PIOs | `0x40001000` | 4 KiB | doorbell, STM select, CTI, F2ATB counters/capture |
| LWH2F PIOs | `0x20001000` | 4 KiB | doorbell alias (`irq_out2`, `irq_in2`) |

Offsets match `KM_DFD/design_vds.tcl` (H2F `0x1020`..`0x1330`, LWH2F `0x1000`/`0x1010`).

Functional (not cycle-accurate): sticky R/W, timestamp latch, synthetic F2ATB
counters/capture on doorbell/CTI writes, host `log info` of ATB stand-in records.
Board hooks **carve/overlay** fabric stubs on `bt_mem`/`phys_mem` (do not append).

## Board wiring

```python
from simmod.km_dfd.board_hooks import add_km_dfd, wire_km_dfd

# add_objects()
add_km_dfd(self)

# post_instantiate()
wire_km_dfd(self._up)
```

Or `./setup-into-simics-project.sh -p ~/km-hps --force`.

## Guest smoke

Phase 2 observe path + Phase 1 regstress: **[docs/KM-SIMICS-DFD.md](../docs/KM-SIMICS-DFD.md)**.

```bash
/usr/local/pve-hps/bin/km-dfd-smoke.sh   # or guest/km-dfd-smoke.sh via scp
osvloaddtoverlay km-simics-dfd
supersmasher -c /usr/share/supersmasher/sample-dfd-regstress-km.cfg
```
