#!/usr/bin/env bash
# Reinitialize hotel Simics project for fpga_simics_test/main/<BUILD>.
#
# Env: WS (default $HOTEL/km-simics), BUILD or SIMICS_VERSION, RES optional.
set -euo pipefail

WS="${WS:-${HOTEL:?set HOTEL or WS}/km-simics}"
BUILD="${BUILD:-${SIMICS_VERSION:?set BUILD or SIMICS_VERSION}}"
RES="${RES:-${SIMICS_RESOURCE:-fpga_simics_test/main/${BUILD}}}"
PROJ="${PROJ:-$WS/$BUILD}"

mkdir -p "$PROJ" "$WS/scripts" "$WS/cache/KM"
cat > "$WS/config.ini" <<EOF
SIMICS_VERSION=$BUILD
SIMICS_RESOURCE=$RES
SIMICS_SCRIPT=targets/km/agilex27-universal.simics
EOF

inner="$WS/scripts/.init-workspace-inner.sh"
cat >"$inner" <<EOS
#!/usr/bin/env bash
set -euo pipefail
PROJ="$PROJ"
RES="$RES"
cd "\$PROJ"
echo "[init] host=\$(hostname) dir=\$PROJ resource=\$RES"
simics_intelfpga_cli --list-platforms
echo "[init] reinitialize..."
simics_intelfpga_cli --reinitialize
echo "[init] deploy agilex27-universal..."
simics_intelfpga_cli --deploy agilex27-universal --force \\
  || simics_intelfpga_cli --deploy agilex27-universal
ls -la
find targets -name '*.simics' 2>/dev/null | head -40 || true
echo "[init] DONE"
EOS
chmod +x "$inner"

if [[ -z "${FPGA_SIMICS_ROOT:-}" ]]; then
  exec arc shell --local "$RES" -- "$inner"
fi
exec "$inner"
