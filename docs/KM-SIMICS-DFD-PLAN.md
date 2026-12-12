# KM DFD → Simics implementation plan

**Status:** Phase 1 done; Phase 2 guest exit criteria verified  

**RTL kit:** `~/git/KM_DFD` (`km_dfd_top` / CoreSight fabric outside HPS)  
**Simics home:** this repo (`frameworks.validation.osv-km-simics-models`)  
**Pattern to copy:** `vsip-memsrc` / `vsip-memsink` (DML + `board_hooks` → `apu.bt_mem`)

## Goal

Make KM_DFD **config and observe paths** usable under KM Simics OSbV (Linux/U-Boot MMIO), without importing Quartus RTL or requiring cycle-accurate ATB.

## Context

| RTL path | Role |
|----------|------|
| **Config** | Avalon PIOs on **hps2fpga** / **lwhps2fpga** (doorbells, STM HE sel, CTI, F2ATB counters/capture) |
| **Trace data** | Loggers → ATB arbiter → `f2atb_trace_source` → HPS **`cs_atb_*`** |

KM Simics interconnect ([KM-SIMICS-AXI.md](./KM-SIMICS-AXI.md)) models H2F/LWH2F as **MNOC/RNOC stub RAMs**, not these PIOs. Fabric IP today is added as **functional DML** mapped onto **`apu.bt_mem`** (Secure + `NS=1<<63`), same as VSIP.

**Chosen approach**

1. **Phase 1:** PIO-bank functional model (software-visible config/status).  
2. **Phase 2:** Synthetic capture/log (stand-in for ATB).  
3. **Phase 3:** Optional product CoreSight (`cs_atb` / STM / CTI) — dependency.  
4. **Phase 4:** DT + OSbV smoke after Phase 1 is green.

```text
APU cpu_mem → bt_mem → km_dfd_pio model
                         └─(optional)→ synthetic ATB/log sink
```

Do **not** load Quartus netlists into Simics.

---

## Address map (from KM_DFD VDS)

Offsets from `design_vds.tcl` `vds::assign_base_address` (relative to bridge).

### Absolute PA (KM Simics fabric windows)

| Window | Simics analogue | Base |
|--------|-----------------|------|
| LWH2F / lwsoc2fpga | RNOC stub | `0x2000_0000` |
| H2F / soc2fpga | MNOC `fabric_mux_0` stub | `0x4000_0000` |

**Absolute = window base + offset.** Confirm against KM HAS/SOCAL if production remaps; until then use Agilex5-matching kit offsets.

### LWH2F-relative

| Offset | Cell |
|--------|------|
| `0x1000` | `irq_out2_pio` |
| `0x1010` | `irq_in2_pio` |

→ e.g. `0x2000_1000`, `0x2000_1010`.

### H2F-relative (primary SW map)

| Offset | Cell |
|--------|------|
| `0x1020` / `0x1030` | `irq_out3` / `irq_in3` |
| `0x1040` / `0x1050` | `jtag_irq0_ack` / `jtag_irq1_ack` |
| `0x1060`–`0x1090` | doorbell timestamps (`jtag_irq0/1_ts`, `lwh2f_irq0_ts`, `h2f_irq0_ts`) |
| `0x10A0` | `stm_hwevent_sel` |
| `0x10B0`+ | CTI PIOs |
| `0x1130`+ | `f2atb_pkt_*` / `f2atb_cap_*` |

→ e.g. ack `0x4000_1050`, ts `0x4000_1060`, STM sel `0x4000_10A0`.

**Phase-0 / Phase-1 map:** see [KM-SIMICS-DFD.md](./KM-SIMICS-DFD.md) (H2F `0x40001000` / 4 KiB, LWH2F `0x20001000` / 4 KiB).

---

## Phase 0 — Spec freeze

- [x] Absolute PA table + R/W summary → [KM-SIMICS-DFD.md](./KM-SIMICS-DFD.md).  
- [x] H2F primary for OSbV smoke; LWH2F doorbell alias included.  
- [x] Non-goals: no TPIU pads, no cycle ATB, overlay DFD subwindow only (carve stub RAM).

---

## Phase 1 — PIO model (unblocks software) — **DONE**

**Repo:** this models tree (`km-dfd/`). Board hooks **overlay** H2F/LWH2F stubs (append caused ambiguous `bt_mem`).

### Exit criteria — **verified** (`devmem2` on OSBV guest)

- Ack / STM / CTI R/W + timestamp latch  
- Capture status/data/pop  
- F2ATB counter clear  
- No ambiguous-map / Simics critical-stop  

Guest automation: `sample-dfd-regstress-km.cfg` + `dfd-pio.reglist` + `km-simics-dfd.dtbo` (see [KM-SIMICS-DFD.md](./KM-SIMICS-DFD.md)).

---

## Phase 2 — Observe without product CoreSight — **model + script ready**

- [x] `f2atb_cap_*` small ring filled on doorbell/CTI stim; SW pops via PIO (`cap_ctrl` bit0 enable).  
- [x] Console log of synthetic ATB records (`source_id`, tag, timestamp, pkt) via DML `log info, 2`.  
- [x] Guest helper `km-dfd-smoke.sh` (km-dfd/guest, km-hps-files/guest-staging, km-pve-hps-content `r6`).

### Exit criteria — **verified** (`km-dfd-smoke.sh` on OSBV guest → `PASS`)

Guest script proves capture/observe path with **no** HPS ETF/TPIU.
Host ATB console lines need a Simics restart to pick up the rebuilt `km-dfd` module (`log info, 2`).

---

## Phase 3 — Product CoreSight (dependency)

Track with Simics engineering (prior theme: SIMICSY-1498 / EBC):

- HPS **F2ATB / `cs_atb`** sink, STM HE, CTI conduits (or documented stubs).  
- Wire model ATB-out only after interface exists.  
- TRACE pads / TPIU = lowest priority for OSbV.

**Does not block Phase 1–2.**

KM-side EBC **software** (communicator / driver) starts as **`osv-ebc/`** in `frameworks.validation.image-keystone.fpga-sut-hps` (same pattern as `osv-i3cdev`); split to its own git later if needed — see [KM-EBC-DRIVER-SCOPE.md](./KM-EBC-DRIVER-SCOPE.md). Do not productize `~/EBC_DFD` Siemens Zynq sources.

---

## Phase 4 — Software / OSbV content

| Area | Status |
|------|--------|
| DTBO `km-simics-dfd` | Done (km-pve-hps-content + fpga-sut dtbo) |
| Supersmasher sample + reglist | Done (`sample-dfd-regstress-km.cfg`, `dfd-pio.reglist`) |
| `km-dfd-smoke.sh` observe path | Done (package in km-pve-hps-content r6; scp staging OK earlier) |
| Docs / applicability | Done (`KM-SIMICS-DFD.md`, `SIMICS_APPLICABILITY.md`) |
| U-Boot `km-tests/dfd.scr` / image republish | Optional follow-up |

---

## Out of scope

- Cycle-accurate ATB/AXI  
- Quartus VDS / synthesis in Simics  
- Full board TRACE I/O  
- SDM NOC leaf modeling  
- Replacing entire H2F/LWH2F stub RAM windows

---

## Suggested order / ETA

| Step | Owner | ETA |
|------|-------|-----|
| Phase 0 map doc | DFD + validation | 1–2 days |
| Phase 1 DML + hooks + install | models repo | ~1 week |
| Phase 2 capture/log | models repo | ~3–5 days |
| Phase 3 CoreSight | Simics eng | dependency |
| Phase 4 DT + OSbV smoke | osv-yocto / fpga-sut | after Phase 1 green |

## References

- RTL kit: `~/git/KM_DFD/README.md`, `design_vds.tcl` (assign_base_address ~2354+)  
- Interconnect: [KM-SIMICS-AXI.md](./KM-SIMICS-AXI.md)  
- VSIP template: `vsip-memsrc/board_hooks.py`, `vsip_memsrc.dml`  
- Install: `setup-into-simics-project.sh`
