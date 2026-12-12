# KM EBC communicator / driver — one-page scope

**Status:** kickoff draft (2026-12-10)  
**Theme:** SIMICSY-1498 / KM DFD Phase 3+ software  
**Reference (do not productize):** `~/EBC_DFD/` — Siemens Zynq A53 EBC-transporter + `EBC_Communicator_User_Guide.pdf`

## Goal

Deliver a **KM-owned** software stack that speaks **EBC** to KM DFD / UltraSoc-class fabric so validation can configure and observe DFD without depending on the Siemens Zynq demo tree.

Primary early target (decision locked for v0 unless revised):

| Role | Platform | Notes |
|------|----------|--------|
| **v0 transport** | KM HPS Linux on OSbV (Simics first, HW later) | USB3 gadget **or** MMIO bridge — pick in Phase 0 spike |
| **Peer** | Host PC (EBC Communicator / script) | Must interop with protocol in the user guide |
| **Config/observe fallback** | Existing H2F/LWH2F DFD PIOs | Already modeled in Simics (`km-dfd`); not replaced by EBC |

## Non-goals (v0)

- Forking / redistributing `debug_zynqa53_ebc-transporter-src` as the KM repo  
- Cycle-accurate ATB or Quartus in Simics  
- Replacing KM DFD RTL kit (`~/git/KM_DFD`) or Simics PIO Phases 1–2  
- Full product CoreSight sink in Simics (still **Simics eng** / Phase 3 dependency)

## What `~/EBC_DFD` is (reference map)

```text
EBC_DFD/
  EBC_Communicator_User_Guide.pdf          # host-side protocol / usage
  debug_zynqa53_ebc-transporter-src/       # Siemens baremetal USB3 EBC gadget
    source/application/ebc-transporter/    # main: UST_USB3_MODE_EBC
    source/demo/ust-usb3/.../ebc-comm/     # class + CH9 + IN/OUT xfer (~1k LOC)
    source/cpu|board|peripherals/...       # Zynq / UltraSoc-specific — do not port wholesale
```

Reuse: protocol framing, USB class behavior, Communicator flows.  
Rewrite: board bring-up, USB controller binding (KM DWC3), build system, license-clean KM sources.

## Decision (production): hardcoded EP — permanent for KM

**Locked:** EBC Communicator ↔ KM gadget use a **fixed bulk EP pair** (IN+OUT, same number). Not autoconfig on the EBC side. This must be chosen **before production** and treated as a **product constant** (host tool + device descriptors + `osv-ebc` + bring-up scripts).

Siemens reference uses **EP1**; Linux composite **`usb_ep_autoconfig()`** usually claims the **lowest free** bulk EP first — so EP1 is the hottest collision with mass-storage / ECM / etc.

### Proposed permanent constant (pick one before tape-out / image freeze)

**USB `bEndpointAddress` number field is 4 bits → valid non-control EPs are 1..15 only. There is no EP 16 on the wire.**  
If HW params say “16 endpoints”, that almost always means **EP0 + EP1..EP15**. “Highest reserved” for EBC ⇒ **`KM_EBC_USB_EP = 15`** (IN 0x8F / OUT 0x0F), not 16.

| Option | EP# | Pros | Cons |
|--------|-----|------|------|
| **A — Siemens parity** | **1** | Matches demo / many Communicator defaults | Collides with every autoconfig function unless EBC claims first always |
| **B — Mid reserve** | **8** | Away from autoconfig’s first picks | Must set Communicator to 8 |
| **C — Highest reserve (chosen direction)** | **15** | Furthest from autoconfig (fills low→high); clear “top slot” policy | Need HW to expose `ep15in`/`ep15out` — **verify** `GHWPARAMS3` / `GHWCFG*` |

**Locked for KM production:** **EP15 IN + EP15 OUT** (`KM_EBC_USB_EP=15`). Driver numbering is 0–15 (EP0 control; EBC owns 15). Confirm on bring-up that KM DWC2/DWC3 actually lists `ep15in`/`ep15out` after reading real HW params (never fake the count).

### Coexistence policy — **LOCKED**

**Chosen approach:** **(A) EBC linked first in gadget setup** + **(B) EP15 autoconfig skip/reserve as safety net.**

| Piece | Requirement |
|-------|-------------|
| **A — Bind order** | ConfigFS / `km-*-gadget-setup` (and `osv-ebc` helper): **link EBC function into `configs/c.1/` first**, then MSC/ECM/…, then write `UDC`. |
| **B — Autoconfig skip** | EP15 excluded from `usb_ep_autoconfig*` search (skip-list or omit `ep15*` from the list). Do **not** fake GHWCFG/GHWPARAMS counts. |
| **Claim** | `osv-ebc` uses `usb_ep_find_by_name("ep15in"/"ep15out")` only — never autoconfig for EBC. |
| **Fail hard** | Missing or already-claimed ep15 → probe/setup **FAIL** (no silent fallback). |
| **Others** | All non-EBC KM gadget functions use autoconfig only; **no** other hardcoded use of EP15. |
| **Docs** | Board/USB bring-up: “EP15 reserved for EBC.” |

**Exclusive-UDC** (EBC-only composition) remains OK for early validation; production shared-UDC path uses A+B above.

### Product constant (fill in when chosen)

```text
KM_EBC_USB_EP     = 15           # LOCKED — max non-control EP (0..15); EBC owns 15
KM_EBC_EP_IN      = 0x8F         # 0x80 | 15
KM_EBC_EP_OUT     = 0x0F
```

Host Communicator, gadget descriptors, and `osv-ebc` all use **15**. Changing later is a **breaking** host/device contract. Autoconfig must skip / never claim EP15 (reserve layer); EBC claims `ep15in`/`ep15out` by name only.

### How EBC allocates EP15 (and how conflicts are prevented)

```text
Boot / UDC probe (dwc2/dwc3)
  └─ read REAL num_eps from GHWCFG2/4 or GHWPARAMS3
  └─ register usb_ep objects ep1..ep{num-1} (names encode HW number)
  └─ [policy] mark EP15 reserved OR omit ep15* from autoconfig list
        (do NOT change the HW param registers / reported silicon count)

Composite bind (LOCKED order)
  ├─ 1) osv-ebc FIRST (ConfigFS link order)
  │     claim: usb_ep_find_by_name(gadget, "ep15in")
  │            usb_ep_find_by_name(gadget, "ep15out")
  │     if NULL or ep->claimed → probe FAIL (no fallback, no autoconfig)
  │     set descriptors bEndpointAddress = 0x8F / 0x0F
  │     usb_ep_enable + queue
  │
  └─ 2) other functions (MSC, ECM, …)
        usb_ep_autoconfig() only
        → walks free eps; EP15 skipped by reserve + already claimed
        → gets ep1, ep2, …
```

**EBC driver steps (device side):**

1. **Probe / `set_alt`:** resolve `ep15in` / `ep15out` by **name** (or UDC `match_ep` for address 15).  
2. **No** `usb_ep_autoconfig()` for EBC.  
3. Fill FS/HS/SS descriptors with **hardcoded** `bEndpointAddress` 0x8F / 0x0F (plus SS companions as needed).  
4. Enable EPs, queue IN/OUT the way Siemens `ebc-comm` does — but on the claimed `usb_ep`s.  
5. If ep15 missing (HW has fewer pipes) → **fail** at probe; do not silently pick another number (would break Communicator).

**Conflict prevention — LOCKED dual layer:**

| Layer | Mechanism | Role |
|-------|-----------|------|
| **A — Bind first** | Gadget setup links EBC into the config **before** any other function | Primary |
| **B — Autoconfig skip** | EP15 never offered by `usb_ep_autoconfig*` | Safety net |
| Claim | EBC `find_by_name` + enable on ep15 | Required |
| Policy | No other function hardcodes 15; docs | Required |

**Host Communicator:** permanently open device EP **15** IN/OUT. Descriptor check on connect is still useful as a sanity assert.

## Phased plan

| Phase | Deliverable | Exit |
|-------|-------------|------|
| **0 — Decide** (≤3 days) | Transport ADR (USB gadget vs host+PIO) + license; **EP15 + bind-first + autoconfig-skip already locked** | Written ADR + Jira epic |
| **1 — Skeleton package** | New top-level folder in fpga-sut-hps (like `osv-i3cdev`) + README + reference notes (no Siemens code) | Builds / packages stub on OSbV or host |
| **2 — Protocol stub** | Host or gadget loopback matching Communicator packet sizes/counters (from guide + `ebc-comm`) | Ping / byte counters |
| **3 — KM bind** | Map to KM USB3 (gadget) **or** document host↔board path; DT / udev as needed | Smoke on Simics USB gadget path or HW |
| **4 — DFD glue** | Optional: EBC commands → DFD PIO / observe (use `km-dfd` + `km-dfd-smoke.sh`) | One config + one observe via EBC |
| **5 — Productize** | Yocto recipes + `packagegroup-osbv` (mirror `osv-i3cdev`); wiki VPD. Split git **only if** needed | Image installs `osv-ebc-driver` / utils; no `~/EBC_DFD` |

## Home for the driver (for now)

**In-tree package** under the existing monorepo (same pattern as I3C):

```text
~/git/frameworks.validation.image-keystone.fpga-sut-hps/
  osv-i3cdev/          # precedent: kernel module + apps/ + debian/
  osv-ebc/             # NEW — KM EBC communicator / driver (proposed name)
  pve-hps-content/
  pve-hps-keystone/
  …
```

- **Yes:** new **folder / debian (or Yocto) package** `osv-ebc` next to `osv-i3cdev`.  
- **No:** new standalone git for v0; extract later if the package outgrows this tree.  
- **No:** Simics DFD PIO stays in `osv-km-simics-models` / `km-dfd`.  
- **No:** do not productize `~/EBC_DFD` (reference + Siemens license only).

## Proposed package layout (`osv-ebc/`)

Mirror `osv-i3cdev` enough to reuse packaging habits:

```text
osv-ebc/
  README.md                 # build, run, license, link to models docs/KM-EBC-DRIVER-SCOPE.md
  Makefile                  # module and/or userspace (as Phase 0 decides)
  apps/                     # ctl / smoke tools (like osv-i3cdev/apps)
  debian/                   # packaging (if this tree uses it for HPS content)
  docs/
    REFERENCE.md            # how to read ~/EBC_DFD + user guide (no vendor sources)
    ADR-0001-transport.md   # USB gadget vs host+PIO
  include/                  # uapi / protocol headers (clean-room)
  # optional later:
  # host/   firmware/   tests/   dts/
```

Keep Siemens sources **outside** this tree; cite `~/EBC_DFD` only in `docs/REFERENCE.md`.

## Owners / dependencies

| Area | Owner |
|------|--------|
| `osv-ebc` package | KM validation (Andrey) — in fpga-sut-hps |
| KM DFD RTL | `~/git/KM_DFD` |
| Simics `km-dfd` PIO / synthetic ATB | models repo (done Phase 1–2) |
| Simics CoreSight / EBC sink model | Simics eng (SIMICSY-1498) — parallel, not a blocker for Phase 0–2 protocol work |
| USB gadget on KM Simics | existing `arc_run-osbv-smp-usb31-device` path |

## Yocto (OSbV) — build & install

Mirror **`osv-i3cdev`**: sources in fpga-sut-hps, recipes in osv-yocto.

| Layer | Path |
|-------|------|
| Sources | `frameworks.validation.image-keystone.fpga-sut-hps/osv-ebc/` |
| Recipe | `frameworks.validation.osv-yocto.osv-yocto/recipes-drivers/osv-ebc/osv-ebc.bb` |
| Image | `packagegroup-osbv.bb` → `osv-ebc-driver` (+ `osv-ebc-utils` if apps) |
| Optional content | gadget setup / DTBO via `pve-hps-content` or `km-pve-hps-content` (EBC-first ConfigFS) |

**Recipe pattern** (copy from `recipes-drivers/osv-i3cdev/osv-i3cdev.bb`):

```bitbake
SUMMARY = "KM EBC USB gadget / communicator"
LICENSE = "CLOSED"
PN = "osv-ebc"

inherit osv-kernel-module   # if shipping a .ko; else adjust for gadget function module

SRC_URI = "git://github.com/altera-innersource/frameworks.validation.image-keystone.fpga-sut-hps.git;branch=master;protocol=https"
SRCREV = "${AUTOREV}"
S = "${UNPACKDIR}/${BP}/osv-ebc"

# OSV_MODULES = "….ko"   # when kernel module exists
# do_compile:append / do_install:append for apps/ (ctl, gadget-setup)
# PACKAGES += "${PN}-utils"
# RPROVIDES:${PN} += "osv-ebc-driver"
```

**`packagegroup-osbv`:**

```bitbake
RDEPENDS:packagegroup-osbv += " \
    osv-ebc-driver \
    osv-ebc-utils \
    "
# or :append:km_osbv_sdmmc if KM-only at first
```

**Install expectations on target:** module/function + helpers under usual paths; gadget setup script enforces **EBC linked first** + EP15 claim; Communicator docs note EP15.

Gadget framework patches (EP15 autoconfig skip), if required out-of-tree, land as **bbappend on kernel/gadget** — track separately from `osv-ebc.bb`.

## Implementation status

| Item | Status |
|------|--------|
| `fpga-sut-hps/osv-ebc/` (`f_ebc.c`, EP15 claim, ConfigFS) | **Added** |
| `km-ebc-gadget-setup.sh` (EBC linked first) | **Added** |
| `osv-yocto/.../osv-ebc.bb` + `packagegroup-osbv` (km) | **Added** |
| EP15 autoconfig skip in kernel/UDC | Still TODO (safety net) |
| Full Communicator protocol (beyond echo loopback) | Follow-on |
| Push `osv-ebc/` to innersource **`KM_Simics`** (recipe `branch=KM_Simics`) | **Done** (`37dbc47c`) |

## Immediate next actions

1. Commit/push `osv-ebc/` on `frameworks.validation.image-keystone.fpga-sut-hps`.  
2. `bitbake osv-ebc` on KM OSbV; smoke with `km-ebc-gadget-setup.sh` + host EP15.  
3. File/link Jira epic (SIMICSY-1498 theme).  
4. Kernel safety net: EP15 skip in autoconfig (bbappend) when needed.  
5. Evolve echo loopback → real EBC framing from Communicator guide.

## Related docs

- [KM-SIMICS-DFD-PLAN.md](./KM-SIMICS-DFD-PLAN.md) — Simics Phases 1–3  
- [KM-SIMICS-DFD.md](./KM-SIMICS-DFD.md) — PIO map + guest smoke  
- Precedent recipe: `osv-yocto/.../recipes-drivers/osv-i3cdev/osv-i3cdev.bb`  
- VPD: OSbV Simics / DFD pages (see weekly WW50-26)
