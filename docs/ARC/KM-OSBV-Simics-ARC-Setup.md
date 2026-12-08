# KM OSBV Simics — ARC setup from scratch

End-to-end guide to run KM OSBV Simics on the ARC / netbatch farm **without changing alisubun1**.

Related Confluence dumps in this folder (`ARC CLI Cheat Sheet`, overlays, multi-ownership) cover general ARC. This page is the **KM OSBV + `fpga_simics_test/main`** path we use in practice.

## Layout (conventions)

| Variable / path | Meaning |
|-----------------|--------|
| `$HOTEL` | `/p/psg/data/<user>` (ARC sets this) |
| `$WS` | Hotel workspace, e.g. `$HOTEL/km-simics` |
| `$BUILD` | Simics main build number, e.g. `7448` |
| `$RES` | `fpga_simics_test/main/$BUILD` |
| `$PROJ` | `$WS/$BUILD` — Simics project (scripts, `images/`, modules) |
| `$MODELS` | `$WS/osv-km-simics-models` — clone of this git repo |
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

## 3. Install OSBV models + patches from this git repo

Clone or rsync **frameworks.validation.osv-km-simics-models** onto hotel:

```bash
MODELS="$WS/osv-km-simics-models"
# From alisubun1 (ControlMaster up), example:
#   rsync -a --delete ~/osbv_simics/frameworks.validation.osv-km-simics-models/ \
#     alisov@10.127.20.33:$MODELS/
#
# Or on ARC if git/network allows:
#   git clone <url> "$MODELS"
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

**Policy:** keep one shared `run-osbv-smp.sh` (and siblings) that works on both desktop `intel-fpga-main` and ARC `fpga_simics_test`. Add thin **`arc_run-*.sh`** wrappers that enter `arc shell --local` when `FPGA_SIMICS_ROOT` is unset.

| Script | Role |
|--------|------|
| `scripts/run-osbv-smp.sh` | Real runner (source env, launch simics). Path check accepts `*fpga_simics_test*` |
| `scripts/arc_run-osbv-smp.sh` | If outside ARC shell -> `arc shell --local $RES -- ...`; else -> `run-osbv-smp.sh` |
| `local-env-main.sh` | Pins `SIMICS_BASE` / `SIMICS_FPGA_ROOT` for the farm package |

Example wrapper (also shipped as `km-hps-files/scripts/arc_run-osbv-smp.sh`):

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Prefer config.ini / env; fallback example build
BUILD="${SIMICS_VERSION:-${BUILD:-7448}}"
RES="${SIMICS_RESOURCE:-fpga_simics_test/main/${BUILD}}"
if [[ -z "${FPGA_SIMICS_ROOT:-}" ]]; then
  exec arc shell --local "$RES" -- "$ROOT/scripts/arc_run-osbv-smp.sh" "$@"
fi
exec "$ROOT/scripts/run-osbv-smp.sh" "$@"
```

Usage from `$PROJ`:

```bash
cd "$PROJ"
./scripts/arc_run-osbv-smp.sh
# or already inside the resource:
arc shell --local "$RES" -- ./scripts/run-osbv-smp.sh
```

Add more wrappers the same way (`arc_run-emul-smp.sh`, ...) as needed; do not fork the body of the runners.

---

## 5. Stage / update OSBV from the web share

Published Yocto images: `http://alisubun1.sj.altera.com/osbv-yo/KM/`.

On ARC, curl into `$HOME` often fails or fills home quota — set the cache on hotel:

```bash
export KM_ARTIFACT_CACHE="$WS/cache/KM"
cd "$PROJ"
source ./set_simics_env_main.sh   # optional; stage does not need Simics running

./scripts/stage-artifact.sh osbv \
  --from http://alisubun1.sj.altera.com/osbv-yo/KM \
  --date latest

ls -la images/osbv | head
```

Pin a date instead of `latest` when you need reproducibility:

```bash
./scripts/stage-artifact.sh osbv \
  --from http://alisubun1.sj.altera.com/osbv-yo/KM \
  --date 2026-12-08
```

Helper: `scripts/arc/stage-osbv.sh`.

Then boot:

```bash
./scripts/arc_run-osbv-smp.sh
# console: telnet 127.0.0.1 9123   (or HOST_SSH_PORT / TELNET_PORT overrides)
```

---

## 6. Helper scripts in this repo

Under `km-hps-files/scripts/arc/` (copied into `$PROJ/scripts/arc/` by setup):

| Script | Purpose |
|--------|---------|
| `select-simics-main.sh [BUILD\|latest]` | Resolve disk build + print `BUILD`/`RES`/`ROOT`; optionally `resource-new` |
| `init-workspace.sh` | `--reinitialize` + deploy `agilex27-universal` into `$WS/$BUILD` |
| `install-extra-modules.sh` | `setup-into-simics-project.sh -c -f` under `arc shell` |
| `stage-osbv.sh` | Stage with `KM_ARTIFACT_CACHE` on hotel |
| `../arc_run-osbv-smp.sh` | ARC-aware launcher for OSBV SMP |

Typical first-time sequence on ARC:

```bash
export WS=$HOTEL/km-simics
# 1-2) select + register + init
eval "$($MODELS/km-hps-files/scripts/arc/select-simics-main.sh latest --export)"
$MODELS/km-hps-files/scripts/arc/init-workspace.sh
# 3) models
$MODELS/km-hps-files/scripts/arc/install-extra-modules.sh
# 5) images
$MODELS/km-hps-files/scripts/arc/stage-osbv.sh
# 4) run
cd "$WS/$BUILD" && ./scripts/arc_run-osbv-smp.sh
```

---

## 7. Refresh checklist

| Goal | Commands |
|------|----------|
| Newer Simics main on disk | `select-simics-main.sh latest`, new `$PROJ`, `init-workspace.sh`, reinstall modules |
| Model / board hook update | rsync/git pull `$MODELS`, then `install-extra-modules.sh` (re-write `local-env-main.sh` if wiped) |
| Newer OSBV image | `stage-osbv.sh` / `stage-artifact.sh ... --date latest` |
| Smoke without guest images | `arc shell --local $RES -- ./simics -batch-mode targets/km/agilex27-universal.simics -e 'run 1000000; quit'` |

---

## 8. Pitfalls

1. **ARC DB tip != disk** — always list `$DEPLOY` and register the build you will use.
2. **`setup --force` overwrites** project scripts and can drop `local-env-main.sh` — restore env + `arc_run-*.sh` after install.
3. **Artifact cache** — use `KM_ARTIFACT_CACHE=$WS/cache/KM`, not `$HOME/...`.
4. **Path checks** — runners must allow `*fpga_simics_test*` (shipped in current kit).
5. **Do not modify alisubun1 Simics** for farm work; hotel + ARC resource only.
6. **ControlMaster** must be started on alisubun1, not inside an existing ARC SSH.
