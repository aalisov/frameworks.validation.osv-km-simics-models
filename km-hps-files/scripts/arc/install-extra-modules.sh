#!/usr/bin/env bash
# Install osv-km-simics-models into hotel project ($WS/$BUILD) via setup-into-simics-project.sh.
#
# Env: WS, BUILD/SIMICS_VERSION, MODELS (default $WS/osv-km-simics-models), RES
set -euo pipefail

WS="${WS:-${HOTEL:?set HOTEL or WS}/km-simics}"
BUILD="${BUILD:-${SIMICS_VERSION:?set BUILD or SIMICS_VERSION}}"
RES="${RES:-${SIMICS_RESOURCE:-fpga_simics_test/main/${BUILD}}}"
PROJ="${PROJ:-$WS/$BUILD}"
MODELS="${MODELS:-$WS/osv-km-simics-models}"
DEPLOY="${FPGA_SIMICS_DEPLOY:-/p/psg/swip/simics_models_1/fpga_simics_test/main}"
ROOT="${ROOT:-$DEPLOY/${BUILD}/linux64/simics}"
SIMICS_BASE="${SIMICS_BASE:-$(readlink -f "$ROOT/simics")}"

if [[ ! -d "$MODELS" || ! -x "$MODELS/setup-into-simics-project.sh" ]]; then
  fetch="$(cd "$(dirname "$0")" && pwd)/fetch-simics-models.sh"
  if [[ -x "$fetch" ]]; then
    echo "[install] MODELS missing; fetching from web share..."
    "$fetch" --ws "$WS" --out "$MODELS"
  else
    echo "ERROR: missing models tree $MODELS" >&2
    echo "       run scripts/arc/fetch-simics-models.sh first (or publish simics-models to the OSBV share)" >&2
    exit 1
  fi
fi
[[ -x "$MODELS/setup-into-simics-project.sh" ]] || {
  echo "ERROR: missing $MODELS/setup-into-simics-project.sh" >&2
  exit 1
}

mkdir -p "$PROJ" "$WS/scripts"

# ARC env helper for --env-script
cat > "$WS/set_simics_env_arc.sh" <<EOF
#!/usr/bin/env bash
if [[ -z "\${FPGA_SIMICS_ROOT:-}" ]]; then
  echo "ERROR: FPGA_SIMICS_ROOT unset; run inside arc shell --local $RES" >&2
  return 1 2>/dev/null || exit 1
fi
export SIMICS_FPGA_ROOT="\$FPGA_SIMICS_ROOT"
export SIMICS_BASE="\$(readlink -f "\$FPGA_SIMICS_ROOT/simics")"
export SIMICS_PROJECT="\${SIMICS_PROJECT:-$PROJ}"
export PATH="\$FPGA_SIMICS_ROOT/bin:\${SIMICS_BASE}/bin:\${PATH}"
echo "SIMICS_FPGA_ROOT=\$SIMICS_FPGA_ROOT"
echo "SIMICS_BASE=\$SIMICS_BASE"
EOF
chmod +x "$WS/set_simics_env_arc.sh"

# Persist local-env for set_simics_env_main.sh (re-written after setup --force)
write_local_env() {
  cat > "$PROJ/local-env-main.sh" <<EOF
# ARC / hotel: fpga_simics_test main/$BUILD
export SIMICS_FPGA_ROOT="$ROOT"
export SIMICS_BASE="$SIMICS_BASE"
EOF
}

inner="$WS/scripts/.install-extra-modules-inner.sh"
cat >"$inner" <<EOS
#!/usr/bin/env bash
set -euo pipefail
cd "$MODELS"
./setup-into-simics-project.sh \\
  -p "$PROJ" \\
  -c \\
  -f \\
  -e "$WS/set_simics_env_arc.sh"
EOS
chmod +x "$inner"

if [[ -z "${FPGA_SIMICS_ROOT:-}" ]]; then
  arc shell --local "$RES" -- "$inner"
else
  "$inner"
fi

# setup --force may overwrite scripts; restore ARC pins + arc_run wrappers + scripts/arc/
write_local_env
shopt -s nullglob
for f in "$MODELS/km-hps-files/scripts"/arc_run*.sh \
         "$MODELS/km-hps-files/scripts"/arc_run_lib.sh; do
  [[ -f "$f" ]] || continue
  cp -f "$f" "$PROJ/scripts/$(basename "$f")"
  chmod +x "$PROJ/scripts/$(basename "$f")"
done
# Always sync helper tree (older kits / partial installs may omit scripts/arc/)
if [[ -d "$MODELS/km-hps-files/scripts/arc" ]]; then
  mkdir -p "$PROJ/scripts/arc"
  cp -a "$MODELS/km-hps-files/scripts/arc/." "$PROJ/scripts/arc/"
  find "$PROJ/scripts/arc" \( -name '*.sh' -o -name '*.py' \) -type f -exec chmod +x {} +
fi
shopt -u nullglob
# Ensure project run script still accepts farm paths (kit should already)
echo "[install] local-env-main.sh restored; modules under $PROJ/modules"
ls -la "$PROJ/modules" | head
ls -la "$PROJ/scripts/arc" 2>/dev/null | head || true
