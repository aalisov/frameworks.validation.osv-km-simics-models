# HPS Simics OSbV validation environment

Guide for **Kinneloa Mesa (KM)** Simics bring-up used by OSbV validation.

KM simulation ships in the Simics 7–based FPGA Simics release. Active model work follows **`fpga_simics_test/main`** drops (not only a frozen 26.3 installer).

KM OSbV binaries come from the `KM_GSRD_26.1` branch of [`frameworks.validation.osv-yocto`](https://github.com/altera-innersource/frameworks.validation.osv-yocto.osv-yocto/tree/KM_GSRD_26.1). Two Yocto machines (multiconfig):

| Machine | Purpose | Root filesystem |
| --- | --- | --- |
| `km_emul` | Fast HPS bring-up; busybox Linux from ramfs. ATF / U-Boot / Linux follow the eSW KM emulator track ([KM ATF, U-Boot, and Linux Emulation](https://altera-corp.atlassian.net/wiki/spaces/PSGLinux/pages/1056899225/KM+ATF+U-Boot+and+Linux+Emulation)). | Busybox initrd (`km-emul-image`) |
| `km_osbv_sdmmc` | Full OS on SD (WIC). ATF and U-Boot match emul; Linux / rootfs are the OSbV image. | WIC → `root=/dev/mmcblk0p2` |

**Default Simics boot path:** **SMP on + SVE on** (`maxcpus=4`, no `arm64.nosve`) via `run-osbv-smp.sh` / `arc_run-osbv-smp.sh`. Expect `nproc` → **4** and SVE in `/proc/cpuinfo`.

---

## Related docs

| Doc | Role |
| --- | --- |
| [KM-OSBV-Simics-ARC-Setup.md](ARC/KM-OSBV-Simics-ARC-Setup.md) | ARC deep dive (full command blocks, helpers, refresh checklist) |
| [HPS-Simics-OSbV-Ubuntu-host-setup.md](HPS-Simics-OSbV-Ubuntu-host-setup.md) | **Physical Ubuntu host** install (`.run`, `~/km-hps`) — linked from this page, not inlined |
| [KM-SIMICS-ETH.md](KM-SIMICS-ETH.md) | Guest eth + host SSH port-in |
| [KM-SIMICS-USBIP.md](KM-SIMICS-USBIP.md) | USBIP bridge / device-mode notes |

This page is the **ARC hotel** install-and-run story. Desktop Ubuntu is a separate document; at **runtime** the same models kit supports both (see [Runtime: ARC vs Ubuntu](#runtime-arc-vs-ubuntu-host)).

Do **not** confuse with [KM Simics - Common Setup](ARC/KM%20Simics%20-%20Common%20Setup.md) (eSW source-tree / peripheral testing flow).

---

## Conventions

| Variable / path | Meaning |
| --- | --- |
| `$HOTEL` | `/p/psg/data/<user>` (set by ARC) |
| `$WS` | Hotel workspace, e.g. `$HOTEL/km-simics` |
| `$BUILD` | Simics main build on disk, e.g. `7448` |
| `$RES` | `fpga_simics_test/main/$BUILD` |
| `$PROJ` / `$KM_HPS` | `$WS/$BUILD` — Simics project (scripts, `images/`, modules) |
| `$MODELS` | `$WS/osv-km-simics-models` — unpacked models kit (**set after fetch**) |
| Artifact root | `http://alisubun1.sj.altera.com/osbv-yo/KM/<DATE\|latest>/` |
| Deploy root | `/p/psg/swip/simics_models_1/fpga_simics_test/main/<BUILD>/linux64/simics` |

**Login jump:** `pgc-int0002` (`10.127.20.33`).  
**Typical `--local` compute:** `pgc-lcfm0016` (`10.127.20.30`).

Do all heavy work under `$HOTEL`. Do **not** stage large artifacts under `$HOME` on ARC.

---

## Shell rules (tcsh / bash / `$MODELS`)

ARC login shell is often **tcsh**. Bash-style multi-assign fails there (`WS: Undefined variable`).

```bash
# On pgc-int0002 / compute — always:
bash
export PATH="/p/psg/ctools/arc/2019.1/bin:$PATH"
export WS="${HOTEL}/km-simics"
export BUILD=7448          # or latest on disk — see deep dive
export KM_HPS="$WS/$BUILD"
export PROJ="$KM_HPS"
```

Use **one `export` per line**. After USB FAT images exist, run the gate via **km-ci** (always installed into the project):

```bash
cd "$KM_HPS"
export KM_CI_USE_ARC=1
./scripts/km-ci/run-gate.sh
```

Optional wrappers (need a current kit / reinstall so `scripts/arc/` exists):

```bash
export MODELS="$WS/osv-km-simics-models"
./scripts/arc/run-uboot-gate.sh
# or: "$MODELS/km-hps-files/scripts/arc/run-uboot-gate.sh"
```

If `$MODELS` is empty, bash expands to `/km-hps-files/...` and you get `No such file or directory`.

---

## Runtime: ARC vs Ubuntu host

One models kit / `setup-into-simics-project.sh` installs **both** script families into the Simics project:

| Host | How to launch OSBV SMP | Env |
| --- | --- | --- |
| ARC / hotel | `./scripts/arc_run-osbv-smp.sh` | Wrapper enters `arc shell --local` when `FPGA_SIMICS_ROOT` is unset |
| Ubuntu desktop | `source ./set_simics_env_main.sh` then `./scripts/run-osbv-smp.sh` | `local-env-main.sh` → `intel-fpga-main` |

km-ci uses the same catalog on both:

- ARC: `KM_CI_USE_ARC=1 ./scripts/km-ci/run-gate.sh` (or `scripts/arc/run-uboot-gate.sh`) → `km_ci_runner` maps to `arc_run-*`
- Desktop: `./scripts/km-ci/run-gate.sh` uses `run-osbv-smp.sh` (auto or `KM_CI_USE_ARC=0`)

Shared runners accept `*intel-fpga-main*` **and** `*fpga_simics_test*`.

---

## 1. Reach ARC (ControlMaster)

From a **local** alisubun1 terminal (not already inside another SSH):

```bash
ssh -o ControlMaster=yes \
    -o ControlPath=/tmp/arc-%r@%h:%p \
    -o ControlPersist=4h \
    alisov@10.127.20.33
```

Keep that session open. Then on ARC: `bash`, set `PATH` / `WS` as above. Sanity: `which arc`, `echo "HOTEL=$HOTEL"`.

---

## 2. Pick Simics main + hotel project

Prefer a build **on disk**, then ensure ARC resource `fpga_simics_test/main/$BUILD` exists. The DB tip is not always present on NFS.

Condensed helper flow (after `$MODELS` exists — or fetch models first, §3, then return here):

```bash
eval "$("$MODELS/km-hps-files/scripts/arc/select-simics-main.sh" latest --export --register)"
"$MODELS/km-hps-files/scripts/arc/init-workspace.sh"
# → $PROJ = $WS/$BUILD with agilex27-universal deployed
```

Full manual `arc resource-new` / `simics_intelfpga_cli --reinitialize` steps: [ARC deep dive §2](ARC/KM-OSBV-Simics-ARC-Setup.md#2-install-or-update-simics-main-release).

---

## 3. Install OSBV models kit (web download)

Primary path on ARC is the **web tarball** next to OSBV images (not a desktop-only git clone):

```text
http://alisubun1.sj.altera.com/osbv-yo/KM/<DATE|latest>/simics-models/
```

```bash
export WS="${HOTEL}/km-simics"
mkdir -p "$WS"
curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/latest/simics-models/fetch-simics-models.sh \
  | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest --ws "$WS"
export MODELS="$WS/osv-km-simics-models"
```

Install into the hotel project (**copy**, farm-safe):

```bash
"$MODELS/km-hps-files/scripts/arc/install-extra-modules.sh"
# copies run-*.sh, arc_run-*.sh, scripts/arc/, km-ci/, targets, modules
```

`setup --force` overwrites project scripts; helpers restore `local-env-main.sh` / `arc_run-*` as needed. Details: [ARC deep dive §3](ARC/KM-OSBV-Simics-ARC-Setup.md#3-install-osbv-models--patches-web-download).

---

## 4. Stage OSBV images

```text
http://alisubun1.sj.altera.com/osbv-yo/KM/<DATE|latest>/osbv_sdmmc/
```

```bash
export KM_ARTIFACT_CACHE="${KM_ARTIFACT_CACHE:-$WS/cache/KM}"
"$MODELS/km-hps-files/scripts/arc/stage-osbv.sh"
# or: cd "$PROJ" && ./scripts/stage-artifact.sh osbv \
#        --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest
```

Staging needs network + write under `$PROJ` / `$KM_ARTIFACT_CACHE` only (no `arc shell`).

---

## 5. Run OSBV on ARC (Linux / U-Boot)

No km-ci. From `$PROJ` (e.g. `$WS/7448`) after stage + install:

```bash
cd "$PROJ"
# once — host-mode USB sticks for SDMMC path (usb.scr / Linux sda)
./scripts/host/make-km-usb-fat-images.sh

# primary: SDMMC WIC → U-Boot / Linux (USB FAT disks attached)
./scripts/arc_run-osbv-smp.sh
./scripts/arc_run-osbv-smp.sh create_hps_eth0_network=TRUE stop_at_uboot=TRUE

# USB3.1 gadget / device
./scripts/arc_run-osbv-smp-usb31-device.sh create_hps_eth0_network=TRUE

# USBIP bridge
./scripts/arc_run-osbv-smp-usb31-usbip.sh

# other terminal (same host):
telnet 127.0.0.1 9123
```

| Wrapper | Inner runner | Use |
| --- | --- | --- |
| `arc_run-osbv-smp.sh` | `run-osbv-smp.sh` | **Default** Linux / U-Boot (SDMMC). Loads `images/usb/km-usb-fat-*.img` (128 MiB / 256 MiB) |
| `arc_run-osbv-smp-usb31-device.sh` | `run-osbv-smp-usb31-device.sh` | USB3.1 gadget / device |
| `arc_run-osbv-smp-usb31-usbip.sh` | `run-osbv-smp-usb31-usbip.sh` | USBIP bridge |
| `arc_run-osbv-smp-usb-boot.sh` | `run-osbv-smp-usb-boot.sh` | **Do not use** with current published board: puts the multi‑GB OSBV WIC on `usb3_disk` (128 MiB) → Simics `image.read … outside image`. Use `arc_run-osbv-smp.sh` instead |

USBIP attach notes: [KM-SIMICS-USBIP.md](KM-SIMICS-USBIP.md).

---

## 6. U-Boot console gate (km-ci) — optional CI only

**For interactive simulation, use §5 (`arc_run-osbv-smp.sh`) — not the gate.** The gate boots Simics, drives U-Boot/Linux via expect, then **stops** Simics. On hotel, web/GitHub publish defaults **off** (`KM_CI_PUBLISH_WEB=0`); set `=1` only when you want status push.

```bash
cd "$KM_HPS"   # …/km-simics/7448 — note leading ./ on scripts
export KM_CI_USE_ARC=1
# optional: export KM_CI_PUBLISH_WEB=0 KM_CI_MAIL_ENABLE=0
./scripts/km-ci/run-gate.sh
```

Exit: `0` = PASS, `1` = FAIL, `2` = BLOCKED. Logs under `$KM_HPS/test-results/<date>/gate/`.

---

## 7. First-time sequence (copy/paste)

```bash
bash
export PATH="/p/psg/ctools/arc/2019.1/bin:$PATH"
export WS="${HOTEL}/km-simics"
mkdir -p "$WS"

curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/latest/simics-models/fetch-simics-models.sh \
  | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest --ws "$WS"
export MODELS="$WS/osv-km-simics-models"

eval "$("$MODELS/km-hps-files/scripts/arc/select-simics-main.sh" latest --export --register)"
"$MODELS/km-hps-files/scripts/arc/init-workspace.sh"
"$MODELS/km-hps-files/scripts/arc/install-extra-modules.sh"
"$MODELS/km-hps-files/scripts/arc/stage-osbv.sh"

cd "$WS/$BUILD"
./scripts/host/make-km-usb-fat-images.sh
./scripts/arc_run-osbv-smp.sh
# U-Boot only: ./scripts/arc_run-osbv-smp.sh create_hps_eth0_network=TRUE stop_at_uboot=TRUE
# Do not use arc_run-osbv-smp-usb-boot.sh on current published kit (WIC ≫ 128 MiB usb3_disk)
```

---

## 8. Publish / refresh artifacts (build host)

On the Yocto / publish machine (not required on ARC to *consume*):

```bash
# Boot images
./scripts/artifacts/collect-km-artifacts.sh both
./scripts/artifacts/publish-km-artifacts.sh both \
  --dest /var/www/html/osbv-yo/KM --latest

# Models kit (separate publisher)
./scripts/artifacts/publish-simics-models.sh \
  --dest /var/www/html/osbv-yo/KM --latest
# or: publish-km-artifacts.sh ... --with-simics-models --models-repo /path/to/models
```

Drop layout:

```text
osbv-yo/KM/<DATE|latest>/{osbv_sdmmc,emul,simics-models}/
```

| Goal | Command |
| --- | --- |
| Newer Simics main on disk | `select-simics-main.sh latest`, new `$PROJ`, reinstall modules |
| Model / board update | re-fetch `simics-models`, `install-extra-modules.sh` |
| Newer OSBV image | `stage-osbv.sh` / `stage-artifact.sh ... --date latest` |
| U-Boot gate | `KM_CI_USE_ARC=1 ./scripts/km-ci/run-gate.sh` |

---

## 9. Pitfalls

1. **tcsh** — start `bash` before any `export` / script path using `$WS` / `$MODELS`.
2. **Unset `$MODELS`** — expands to `/km-hps-files/...`; set `MODELS` after fetch, or call `$KM_HPS/scripts/arc/...`.
3. **ARC DB tip ≠ disk** — list NFS deploy and register that build.
4. **`setup --force`** overwrites project scripts / can drop `local-env-main.sh` — re-run ARC install helpers.
5. **Artifact cache** — `KM_ARTIFACT_CACHE=$WS/cache/KM`, not `$HOME`.
6. **ControlMaster** — start from alisubun1, not from inside an existing ARC SSH.
7. **Do not modify alisubun1 Simics** for farm work; hotel + ARC resource only.
8. **Ubuntu host** — see [HPS-Simics-OSbV-Ubuntu-host-setup.md](HPS-Simics-OSbV-Ubuntu-host-setup.md).

---

## Quick reference

```bash
# ARC — interactive sim (USB FAT already created; not the gate)
cd "$WS/$BUILD"
./scripts/arc_run-osbv-smp.sh
# other terminal:
telnet 127.0.0.1 9123
```
