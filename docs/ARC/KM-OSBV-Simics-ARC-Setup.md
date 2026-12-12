# KM OSBV Simics — ARC setup from scratch

End-to-end guide to run KM OSBV Simics on the ARC / netbatch farm **without changing alisubun1**.

**Wiki entry points:** [HPS Simics OSbV validation environment](../HPS-Simics-OSbV-validation-environment.md) (ARC primary) · [Ubuntu host setup](../HPS-Simics-OSbV-Ubuntu-host-setup.md) (separate desktop doc).

Related Confluence dumps in this folder (`ARC CLI Cheat Sheet`, overlays, multi-ownership) cover general ARC. This page is the **KM OSBV + `fpga_simics_test/main`** detailed path we use in practice.

## Layout (conventions)

| Variable / path | Meaning |
|-----------------|--------|
| `$HOTEL` | `/p/psg/data/<user>` (ARC sets this) |
| `$WS` | Hotel workspace, e.g. `$HOTEL/km-simics` |
| `$BUILD` | Simics main build number, e.g. `7448` |
| `$RES` | `fpga_simics_test/main/$BUILD` |
| `$PROJ` | `$WS/$BUILD` — Simics project (scripts, `images/`, modules) |
| `$MODELS` | `$WS/osv-km-simics-models` — unpacked models kit (from web tarball) |
| Deploy root | `/p/psg/swip/simics_models_1/fpga_simics_test/main/<BUILD>/linux64/simics` (also via `/nfs/site/disks/simics_models_1/...`) |

**Login jump** (password / ControlMaster): `pgc-int0002` (`10.127.20.33`).  
**Typical compute host for interactive / `--local`:** `pgc-lcfm0016` (`10.127.20.30`).

Do all heavy work under `$HOTEL` (quota lives there). Do **not** stage large artifacts under `$HOME` on ARC.

---

## 0. Reach ARC from alisubun1 (ControlMaster)

ARC login is password-only. From a **local** alisubun1 terminal (not already inside another SSH):

```bash
ssh -o ControlMaster=yes \
    -o ControlPath=/tmp/arc-%r@%h:%p \
    -o ControlPersist=4h \
    alisov@10.127.20.33
```

Keep that session open. Other tools/shells can reuse the multiplex socket with the same `ControlPath`.

---

## 1. Configure ARC environment

On the ARC host (`pgc-int0002` or a compute node):

```bash
# Prefer bash for scripts (login shell is often tcsh)
bash
export PATH="/p/psg/ctools/arc/2019.1/bin:$PATH"
which arc
echo "HOTEL=$HOTEL"   # expect /p/psg/data/<user>
```

Optional persistent hotel workspace:

```bash
export WS="${HOTEL}/km-simics"
mkdir -p "$WS"/{scripts,cache/KM}
```

Sanity:

```bash
arc help simple | head
arc resource-list fpga_simics_test 2>&1 | head
```

---

## 2. Install or update Simics `main` release

Simics packages live on NFS under:

```text
/p/psg/swip/simics_models_1/fpga_simics_test/main/<BUILD>/
```

ARC must also have a matching **resource** `fpga_simics_test/main/<BUILD>`. The DB tip is not always on disk (e.g. tip `7175` missing while `7448` exists) — always prefer **what is on disk**, then register if needed.

### 2a. Pick a build: specific number **or** latest on disk

```bash
DEPLOY=/p/psg/swip/simics_models_1/fpga_simics_test/main

# Latest numeric build present on disk:
BUILD=$(ls -1 "$DEPLOY" | grep -E '^[0-9]+$' | sort -n | tail -1)
echo "latest on disk: $BUILD"

# Or pin explicitly:
# BUILD=7448

RES="fpga_simics_test/main/${BUILD}"
ROOT="$DEPLOY/${BUILD}/linux64/simics"
ls -la "$ROOT"
readlink -f "$ROOT/simics"   # e.g. .../simics-7.119.0
```

Or use the helper from this repo (after clone, section 3):

```bash
# latest
"$MODELS/km-hps-files/scripts/arc/select-simics-main.sh"
# specific
"$MODELS/km-hps-files/scripts/arc/select-simics-main.sh" 7448
```

### 2b. Ensure the ARC resource exists

```bash
if ! arc resource "$RES" >/dev/null 2>&1; then
  SIMICS_VER=$(basename "$(readlink -f "$ROOT/simics")")
  arc resource-new "$RES" \
    version=main \
    build="$BUILD" \
    project=fpga_simics \
    QUALIFIED_BUILD=1 \
    QUALIFIED_INTERNAL_BUILD=1 \
    deploy_root=/p/psg/swip/simics_models_1 \
    FPGA_SIMICS_ROOT="$ROOT" \
    FPGA_SIMICS_PATH='$FPGA_SIMICS_ROOT/bin' \
    SIMICS_BASE_ROOT_DIR="\$FPGA_SIMICS_ROOT/${SIMICS_VER}" \
    synced_from=png
fi
arc resource "$RES" | head -30
```

### 2c. Create / reinitialize the Simics project under hotel

```bash
PROJ="$WS/$BUILD"
mkdir -p "$PROJ"
# Must run inside the resource shell so FPGA_SIMICS_ROOT / CLI are set:
arc shell --local "$RES" -- bash -lc "
  set -e
  cd '$PROJ'
  simics_intelfpga_cli --list-platforms
  simics_intelfpga_cli --reinitialize
  simics_intelfpga_cli --deploy agilex27-universal --force \
    || simics_intelfpga_cli --deploy agilex27-universal
  ls -la
  find targets -name '*.simics' | head
"
```

Helper equivalent: `scripts/arc/init-workspace.sh` (see section 6).

Write a small project pin file (optional but useful):

```bash
cat > "$WS/config.ini" <<EOF
SIMICS_VERSION=$BUILD
SIMICS_RESOURCE=$RES
SIMICS_SCRIPT=targets/km/agilex27-universal.simics
EOF
```

---

## 3. Install OSBV models + patches (web download)

Fetch the models kit from the OSBV web share (same place as the OSBV image drop):

```text
http://alisubun1.sj.altera.com/osbv-yo/KM/<DATE|latest>/simics-models/
  osv-km-simics-models.tar.gz
  SHA256SUMS
  MANIFEST.txt
  fetch-simics-models.sh
```

Live: `latest` → `2026-12-08` (kit git `00ee76e`, ~169 KiB).

### Download + unpack on ARC (hotel)

```bash
export WS="${HOTEL}/km-simics"
mkdir -p "$WS"
curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/latest/simics-models/fetch-simics-models.sh \
  | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest --ws "$WS"
# → $WS/osv-km-simics-models/
export MODELS="$WS/osv-km-simics-models"
```

To match a specific OSBV date instead of `latest`:

```bash
curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/2026-12-08/simics-models/fetch-simics-models.sh \
  | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date 2026-12-08 --ws "$WS"
```

Point the project at the ARC Simics tree via `local-env-main.sh` (survives across runs; recreate after `setup --force` if overwritten — helpers restore it):

```bash
SIMICS_BASE="$(readlink -f "$ROOT/simics")"
cat > "$PROJ/local-env-main.sh" <<EOF
# ARC / hotel: fpga_simics_test main/$BUILD (not a desktop intel-fpga-main install)
export SIMICS_FPGA_ROOT="$ROOT"
export SIMICS_BASE="$SIMICS_BASE"
EOF
```

Also keep a shell helper used during module builds:

```bash
cat > "$WS/set_simics_env_arc.sh" <<'EOF'
#!/usr/bin/env bash
# Map ARC fpga_simics_test resource env -> SIMICS_BASE / SIMICS_FPGA_ROOT
if [[ -z "${FPGA_SIMICS_ROOT:-}" ]]; then
  echo "ERROR: FPGA_SIMICS_ROOT unset; run inside arc shell --local fpga_simics_test/main/<BUILD>" >&2
  return 1 2>/dev/null || exit 1
fi
export SIMICS_FPGA_ROOT="$FPGA_SIMICS_ROOT"
if [[ -d "$FPGA_SIMICS_ROOT/simics" ]]; then
  export SIMICS_BASE="$(readlink -f "$FPGA_SIMICS_ROOT/simics")"
else
  echo "ERROR: missing $FPGA_SIMICS_ROOT/simics" >&2
  return 1 2>/dev/null || exit 1
fi
export PATH="$FPGA_SIMICS_ROOT/bin:${SIMICS_BASE}/bin:${PATH}"
echo "SIMICS_FPGA_ROOT=$SIMICS_FPGA_ROOT"
echo "SIMICS_BASE=$SIMICS_BASE"
EOF
chmod +x "$WS/set_simics_env_arc.sh"
```

Install modules (VSIP / KM-DFD / P3T1755), board patches, and km-hps scripts **with copy** (farm-safe):

```bash
export SIMICS_PROJECT="$PROJ"
arc shell --local "$RES" -- bash -lc "
  set -e
  cd '$MODELS'
  ./setup-into-simics-project.sh \
    -p '$PROJ' \
    -c \
    -f \
    -e '$WS/set_simics_env_arc.sh'
"
```

Helper: `scripts/arc/install-extra-modules.sh`.

**Important:** `setup-into-simics-project.sh --force` overwrites project scripts from `km-hps-files/`. Current kit accepts `*fpga_simics_test*` in `set_simics_env_main.sh` / `run-*.sh`. If you reinstall an older kit, re-apply `local-env-main.sh` and re-copy `arc_run-*.sh` (or re-run the ARC helpers).

---

## 4. Run scripts for ARC (`arc_run-*.sh`)

**Policy:** shared `run-*.sh` runners accept desktop `intel-fpga-main` **and** ARC `fpga_simics_test`. Thin **`arc_run-*.sh`** wrappers enter `arc shell --local` when `FPGA_SIMICS_ROOT` is unset (shared logic in `scripts/arc_run_lib.sh`).

| Wrapper | Inner runner | Use |
|---------|--------------|-----|
| `scripts/arc_run-osbv-smp.sh` | `run-osbv-smp.sh` | **Default** Linux / U-Boot via SDMMC; loads FAT `km-usb-fat-*.img` |
| `scripts/arc_run-osbv-smp-usb31-device.sh` | `run-osbv-smp-usb31-device.sh` | USB3.1 gadget / device |
| `scripts/arc_run-osbv-smp-usb31-usbip.sh` | `run-osbv-smp-usb31-usbip.sh` | USBIP bridge |
| `scripts/arc_run-osbv-smp-usb-boot.sh` | `run-osbv-smp-usb-boot.sh` | **Broken on current published kit** — see note below |

Also: `$PROJ/local-env-main.sh` pins farm `SIMICS_BASE` / `SIMICS_FPGA_ROOT`; `$WS/config.ini` may pin `SIMICS_VERSION` / `SIMICS_RESOURCE`.

How wrappers pick `$RES` (in order): env → `$WS/config.ini` / `$PROJ/config.ini` → infer from `local-env-main.sh` paths → else error.

**USB FAT (for SDMMC path host sticks / `usb.scr` / Linux `sda` only):** board `usb3_disk` = 128 MiB, `usb3_hs_disk` = 256 MiB. Create matching images **once**:

```bash
cd "$PROJ"   # e.g. $WS/7448
./scripts/host/make-km-usb-fat-images.sh
# → images/usb/km-usb-fat-128m.img (128 MiB)
# → images/usb/km-usb-fat-hs-256m.img (256 MiB)
```

`boot-to-osbv-smp-linux.simics` loads those by default. Do **not** clear `usb3_*_image_filename` if you want USB mass-storage while booting from SDMMC.

**Run simulation** (staged OSBV images + FAT above):

```bash
cd "$PROJ"
./scripts/arc_run-osbv-smp.sh
./scripts/arc_run-osbv-smp.sh create_hps_eth0_network=TRUE stop_at_uboot=TRUE
./scripts/arc_run-osbv-smp-usb31-device.sh create_hps_eth0_network=TRUE
./scripts/arc_run-osbv-smp-usb31-usbip.sh
# already inside the resource shell:
#   arc shell --local "$RES" -- ./scripts/run-osbv-smp.sh
# console: telnet 127.0.0.1 9123
```

**`arc_run-osbv-smp-usb-boot.sh` (published `latest`):** maps the multi‑GB OSBV WIC onto `usb3_disk` (128 MiB) and aborts with `image.read … outside image`. **Skip it** — boot Linux/U-Boot with `arc_run-osbv-smp.sh` (SDMMC) instead.

**USBIP notes on ARC:** the guest/device-mode runners work with the farm Simics package the same way as desktop. Host attach still uses `scripts/host/km-usbip-attach.sh` on the compute host once the bridge listens; if the USBIP **bridge model** is missing from the Simics drop, see `docs/KM-SIMICS-USBIP.md` (`REQUIRE_USBIP_BRIDGE=0` is the default).

`install-extra-modules.sh` re-copies all `arc_run*.sh` + `arc_run_lib.sh` into `$PROJ/scripts/` after `setup --force`.

## 5. Stage / update OSBV from the web share

Boot images live next to the models kit:

```text
http://alisubun1.sj.altera.com/osbv-yo/KM/<DATE|latest>/osbv_sdmmc/
```

Live: `latest` → `2026-12-08` (same drop as `simics-models/`).

On ARC, keep the download cache on hotel (not `$HOME`):

```bash
export WS="${HOTEL}/km-simics"
export BUILD="${BUILD:-$SIMICS_VERSION}"   # e.g. 7448
export KM_ARTIFACT_CACHE="${KM_ARTIFACT_CACHE:-$WS/cache/KM}"
```

Preferred — helper (sets cache + calls `stage-artifact.sh`):

```bash
# optional overrides: KM_OSBV_FROM, KM_OSBV_DATE
"$MODELS/km-hps-files/scripts/arc/stage-osbv.sh"
# or after install, from the project:
#   $PROJ/scripts/arc/stage-osbv.sh
```

Equivalent manual:

```bash
cd "$PROJ"   # e.g. $WS/7448
./scripts/stage-artifact.sh osbv \
  --from http://alisubun1.sj.altera.com/osbv-yo/KM \
  --date latest
# pin: --date 2026-12-08
ls -la images/osbv | head
```

Staging does **not** need `arc shell` or `set_simics_env_main.sh` — only network + write access under `$PROJ` / `$KM_ARTIFACT_CACHE`.

Then create USB FAT images (once) and boot:

```bash
cd "$PROJ"
./scripts/host/make-km-usb-fat-images.sh
./scripts/arc_run-osbv-smp.sh
# console: telnet 127.0.0.1 9123   (or TELNET_PORT / HOST_SSH_PORT overrides)
```


## 6. U-Boot console gate (km-ci) — optional CI only

**Interactive Simics = §4 / §5 (`./scripts/arc_run-osbv-smp.sh`), not the gate.** The gate is an automated expect session that starts Simics, runs U-Boot/Linux checks, then **stops** the sim. Hotel defaults: `KM_CI_PUBLISH_WEB=0` (no GitHub). Set `KM_CI_PUBLISH_WEB=1` only for CI status push.

```bash
cd "$KM_HPS"
export KM_CI_USE_ARC=1
# optional silence: export KM_CI_PUBLISH_WEB=0 KM_CI_MAIL_ENABLE=0
./scripts/km-ci/run-gate.sh
# exit 0=PASS, 1=FAIL, 2=BLOCKED — logs under ${KM_CI_RESULTS:-…}/gate/
```

Keep a sim up (USB FAT from §4; do **not** clear `usb3_*_image_filename`):

```bash
cd "$KM_HPS"
./scripts/arc_run-osbv-smp.sh
# or stop in U-Boot:
./scripts/arc_run-osbv-smp.sh create_hps_eth0_network=TRUE stop_at_uboot=TRUE
# other terminal: telnet 127.0.0.1 9123
```

Long sims (`launch-long-sims.sh` / catalog `long-sims.list`) use the same `km_ci_runner` mapping (`arc_run-osbv-smp.sh`, `arc_run-osbv-smp-usb31-usbip.sh`, …). `stop-simics.sh` recognizes `arc_run-*` / `fpga_simics_test` cmdlines.

## 7. Helper scripts in this repo

Under `km-hps-files/scripts/arc/` (copied into `$PROJ/scripts/arc/` by setup):

| Script | Purpose |
|--------|---------|
| `select-simics-main.sh [BUILD\|latest]` | Resolve disk build + print `BUILD`/`RES`/`ROOT`; optionally `resource-new` |
| `init-workspace.sh` | `--reinitialize` + deploy `agilex27-universal` into `$WS/$BUILD` |
| `fetch-simics-models.sh` | Download/unpack models tarball from OSBV web share |
| `install-extra-modules.sh` | `setup-into-simics-project.sh -c -f` under `arc shell` |
| `stage-osbv.sh` | Stage with `KM_ARTIFACT_CACHE` on hotel |
| `../arc_run-osbv-smp.sh` | ARC-aware launcher for OSBV SMP |
| `../arc_run-osbv-smp-usb31-*.sh` | USB device / USBIP wrappers (`usb-boot` broken on current kit — use `arc_run-osbv-smp.sh`) |
| `run-uboot-gate.sh` | km-ci U-Boot console gate via `arc_run-osbv-smp.sh` |

Typical first-time sequence on ARC:

```bash
bash
export PATH="/p/psg/ctools/arc/2019.1/bin:$PATH"
export WS="${HOTEL}/km-simics"
mkdir -p "$WS"
# 3) fetch models kit from web (bootstrap)
curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/latest/simics-models/fetch-simics-models.sh \
  | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest --ws "$WS"
export MODELS="$WS/osv-km-simics-models"
# 1-2) select + register + init
eval "$("$MODELS/km-hps-files/scripts/arc/select-simics-main.sh" latest --export --register)"
"$MODELS/km-hps-files/scripts/arc/init-workspace.sh"
# install modules into project
"$MODELS/km-hps-files/scripts/arc/install-extra-modules.sh"
# 5) images
"$MODELS/km-hps-files/scripts/arc/stage-osbv.sh"
# 4) run
cd "$WS/$BUILD"
./scripts/host/make-km-usb-fat-images.sh
./scripts/arc_run-osbv-smp.sh
# U-Boot: ./scripts/arc_run-osbv-smp.sh create_hps_eth0_network=TRUE stop_at_uboot=TRUE
# skip: ./scripts/arc_run-osbv-smp-usb-boot.sh  (WIC ≫ 128 MiB usb3_disk on published kit)
```

---

## 8. Refresh checklist

| Goal | Commands |
|------|----------|
| Newer Simics main on disk | `select-simics-main.sh latest`, new `$PROJ`, `init-workspace.sh`, reinstall modules |
| Model / board hook update | `fetch-simics-models.sh --date latest` (or matching OSBV date), then `install-extra-modules.sh` |
| Newer OSBV image | `stage-osbv.sh` / `stage-artifact.sh ... --date latest` |
| Smoke without guest images | `arc shell --local $RES -- ./simics -batch-mode targets/km/agilex27-universal.simics -e 'run 1000000; quit'` |
| U-Boot console gate | `KM_CI_USE_ARC=1 ./scripts/km-ci/run-gate.sh` (or `scripts/arc/run-uboot-gate.sh`) |

---

## 9. Pitfalls

1. **tcsh / unset `$MODELS`** — start `bash`; one `export` per line; set `MODELS` after fetch or call `$PROJ/scripts/arc/...` (empty `$MODELS` → `/km-hps-files/...`).
2. **USB FAT images** — run `./scripts/host/make-km-usb-fat-images.sh` before `arc_run-osbv-smp.sh`; sizes must be 128 MiB / 256 MiB. Do **not** use `arc_run-osbv-smp-usb-boot.sh` on the current published kit (OSBV WIC ≫ 128 MiB `usb3_disk` → `image.read outside image`).
3. **ARC DB tip != disk** — always list `$DEPLOY` and register the build you will use.
4. **`setup --force` overwrites** project scripts and can drop `local-env-main.sh` — restore env + `arc_run-*.sh` + `scripts/arc/` after install (`install-extra-modules.sh` re-syncs them). If `./scripts/arc/run-uboot-gate.sh` is missing, use `KM_CI_USE_ARC=1 ./scripts/km-ci/run-gate.sh`.
5. **Artifact cache** — use `KM_ARTIFACT_CACHE=$WS/cache/KM`, not `$HOME/...`.
6. **Path checks** — runners must allow `*fpga_simics_test*` (shipped in current kit).
7. **Do not modify alisubun1 Simics** for farm work; hotel + ARC resource only.
8. **ControlMaster** must be started on alisubun1, not inside an existing ARC SSH.
