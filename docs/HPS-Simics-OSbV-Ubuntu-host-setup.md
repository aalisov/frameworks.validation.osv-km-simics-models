# HPS Simics OSbV — Ubuntu host setup

Physical **Ubuntu** workstation (e.g. alisubun1) install for KM OSbV Simics: local `intel-fpga-main` tree, project at `~/km-hps`, desktop runners.

**Validation on ARC / hotel** lives on the main page: [HPS-Simics-OSbV-validation-environment.md](HPS-Simics-OSbV-validation-environment.md).  
ARC deep dive: [KM-OSBV-Simics-ARC-Setup.md](ARC/KM-OSBV-Simics-ARC-Setup.md).

At **runtime**, the same models kit installs both desktop `run-*-smp.sh` and ARC `arc_run-*.sh` wrappers. On Ubuntu you use the desktop runners; ignore `arc_run-*` unless you intentionally test farm wrappers.

**Default boot:** SMP + SVE (`run-osbv-smp.sh`). Expect `nproc` → **4**.

---

## 1. Install Simics (intel-fpga-main)

### 1.1 Obtain the package

Internal main drops (example layout — pick a build that exists on your share):

```text
/nfs/site/disks/simics_models_1/fpga_simics_test/main/<BUILD>/linux64-tar/
  AlteraSimicsSetup-intel-fpga_main.0.<BUILD>-linux.run
```

Or use ARC packaging / installer flows documented for your site. Prefer a tree that includes **`simics-intelfpga-internal-*`** (provides `km_hps_dsu_120` for SMP). Do **not** use an External-only (`intelfpga-ext`) tree for the mainline SMP+SVE path.

### 1.2 Run the installer

Decide an install root. Fresh: e.g. `~/intelFPGA_pro/intel-fpga-main.<BUILD>`. Upgrade: install **side-by-side**, then retarget the project env (do not overwrite a known-good tree until smoke passes).

```bash
cd ~/SIMICS_REL/<BUILD>/linux64-tar   # wherever you copied the .run
./AlteraSimicsSetup-intel-fpga_main.0.<BUILD>-linux.run \
  --mode text --accept_eula 1 \
  --installdir "$HOME/intelFPGA_pro/intel-fpga-main.<BUILD>"
```

Sanity under `--installdir` `…/simics/`:

- `simics-7.*` with `bin/simics`
- `simics-intelfpga-internal-*`
- `simics-python-*`, `simics-gdb-*`, …
- `platforms/agilex72-universal/` (or current agilex27 / KM board platforms for your drop)

---

## 2. Create project + install OSbV models kit

**Fresh:** create `~/km-hps` (or let setup create it).  
**Upgrade:** keep the project; retarget `local-env-main.sh` and re-run setup with `--force`.

### 2.1 Point env at the install

```bash
mkdir -p ~/km-hps
# After first setup you will have local-env-main.sh; create/edit:
cat > ~/km-hps/local-env-main.sh <<EOF
export SIMICS_BASE="$HOME/intelFPGA_pro/intel-fpga-main.<BUILD>/simics/simics-7.XXX.Y"
export SIMICS_FPGA_ROOT="$HOME/intelFPGA_pro/intel-fpga-main.<BUILD>/simics"
EOF
# Use the real simics-7.* path (…/bin/simics).
```

### 2.2 Obtain the models kit

**Preferred (same drop as ARC):** web tarball:

```bash
mkdir -p ~/OSbV-Simics && cd ~/OSbV-Simics
curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/latest/simics-models/fetch-simics-models.sh \
  | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest --ws "$PWD"
export MODELS="$PWD/osv-km-simics-models"
```

**Alternative:** clone the models repo if you develop models locally:

```bash
mkdir -p ~/OSbV-Simics && cd ~/OSbV-Simics
git clone https://github.com/aalisov/frameworks.validation.osv-km-simics-models.git
export MODELS="$PWD/frameworks.validation.osv-km-simics-models"
```

### 2.3 Install into `~/km-hps`

```bash
cd "$MODELS"
./setup-into-simics-project.sh -p ~/km-hps --force
```

That copies `set_simics_env_main.sh`, `scripts/` (including `run-*-smp.sh`, `arc_run-*.sh`, `km-ci/`, `arc/`), `targets/`, links extra modules, imports/patches the KM universal board, and builds project modules.

On Simics series upgrade, **`--force`** so the board is re-imported from the new `platforms/`.

Verify:

```bash
cd ~/km-hps && source ./set_simics_env_main.sh
# expect SIMICS_BASE under your install; packages OK for km_hps_dsu_120
```

Useful flags: `--force`, `--scripts-only`, `--models-only`, `--no-build`, `--copy`.

---

## 3. Stage KM OSbV boot images

Images come from KM OSbV Yocto builds, not from the Simics package.

**From the web share** (canonical):

```bash
cd ~/km-hps
./scripts/stage-artifact.sh osbv \
  --from http://alisubun1.sj.altera.com/osbv-yo/KM \
  --date latest
# pin: --date 2026-12-08
```

**From a local collect** (if you built Yocto yourself):

```bash
./scripts/stage-artifact.sh osbv \
  --deploy ~/WORK/KM/yocto/build/collected-binaries/osbv_sdmmc
```

Emul (optional):

```bash
./scripts/stage-artifact.sh emul \
  --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest
```

Staged tree: `~/km-hps/images/osbv/` (WIC, SPL `.bin`, ITB, Image, DTB, …).

---

## 4. Run simulation

```bash
cd ~/km-hps
source ./set_simics_env_main.sh
# USB mass-storage FAT (once; 128 MiB + 256 MiB) — needed for usb.scr / Linux sda
./scripts/host/make-km-usb-fat-images.sh
./scripts/run-osbv-smp.sh
# or stop in U-Boot (gate-style):
# ./scripts/run-osbv-smp.sh create_hps_eth0_network=TRUE stop_at_uboot=TRUE
# second terminal:
telnet 127.0.0.1 9123
```

| Runner | Purpose |
| --- | --- |
| `run-osbv-smp.sh` | **Default** OSBV WIC on SDMMC, SMP+SVE (Linux / U-Boot) |
| `run-emul-smp.sh` | Emul initrd path |
| `run-osbv-smp-usb31-device.sh` | USB3.1 gadget / device |
| `run-osbv-smp-usb31-usbip.sh` | USBIP bridge path |
| `run-osbv-smp-usb-boot.sh` | **Skip** on current kit — WIC does not fit 128 MiB `usb3_disk`; use `run-osbv-smp.sh` |

Quit Simics before re-running a boot script (platform create is inside the board `.simics`).

**U-Boot console gate (desktop):**

```bash
export KM_HPS=~/km-hps
# KM_CI_USE_ARC unset/auto → desktop run-osbv-smp.sh
./scripts/km-ci/run-gate.sh
```

Eth / SSH / USBIP: [KM-SIMICS-ETH.md](KM-SIMICS-ETH.md), [KM-SIMICS-USBIP.md](KM-SIMICS-USBIP.md). More runner notes: `km-hps-files/scripts/README.main-smp.md` (installed as project README).

---

## 5. Publish from the Yocto host

```bash
./scripts/artifacts/collect-km-artifacts.sh both
./scripts/artifacts/publish-km-artifacts.sh both \
  --dest /var/www/html/osbv-yo/KM --latest \
  --collect-root "$HOME/WORK/KM/yocto/build/collected-binaries"

# Models kit for ARC + desktop consumers:
./scripts/artifacts/publish-simics-models.sh \
  --dest /var/www/html/osbv-yo/KM --latest
```

Consumers stage from `http://alisubun1.sj.altera.com/osbv-yo/KM/…` (not the old `share/KM` path).

---

## 6. Fresh vs upgrade

| Step | Fresh setup | Upgrade Simics build |
| --- | --- | --- |
| Installer `.run` | Install to new dir | Side-by-side new dir |
| `local-env-main.sh` | Create BASE/ROOT | Retarget to new paths |
| `setup-into-simics-project.sh --force` | Yes | Yes (re-import board) |
| Stage WIC/Image | Yes | Re-stage if needed; often reuse |
| Keep old tree | N/A | Keep previous until smoke passes |

---

## 7. Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Could not find intel-fpga-main` | Wrong path / only `ext` | Install Internal main; fix `local-env-main.sh` |
| `missing main packages` / only `intelfpga-ext` | External stub DSU | Need `simics-intelfpga-internal-*` |
| `no Makefile/GNUmakefile` | Project not set up | `"$SIMICS_BASE/bin/project-setup" --ignore-existing-files .` |
| Board / fixed `.simics` missing | Kit incomplete | Re-run `setup-into-simics-project.sh --force` |
| `g0-dram` / `0xbc800000` | SM auto DRAM on KM | `mem=1792M` + HWAPI allocate range (see main OSbV docs / VSIP notes) |

---

## 8. Operational notes

1. Do **not** use Agilex5 SPL/U-Boot on KM Simics — wrong address map.
2. FIT embeds ATF — rebuild `u-boot.itb` after changing ATF / `ATF_SVE_DEFAULT`.
3. Keep `images/emul` and `images/osbv` separate.
4. Copy binaries into `images/{emul,osbv}`; do not rely on symlinks into another machine’s Yocto `tmp-*`.
5. Project layout and knobs (`TELNET_PORT`, `ARTIFACTS_DIR`, …): after setup, see project `README.KM-SIMICS.md` / `scripts/README.main-smp.md`.

---

## Quick reference

```bash
cd ~/km-hps
source ./set_simics_env_main.sh
./scripts/stage-artifact.sh osbv --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest
./scripts/run-osbv-smp.sh
# other terminal:
telnet 127.0.0.1 9123
```
