#!/usr/bin/env bash
# Run U-Boot console gate (km-ci/run-gate.sh) against an ARC hotel project.
#
# Prefer (always present after project install):
#   cd $WS/$BUILD && KM_CI_USE_ARC=1 ./scripts/km-ci/run-gate.sh
# This wrapper is the same thing with KM_CI_USE_ARC=1 preset:
#   export WS=$HOTEL/km-simics BUILD=7448
#   $MODELS/km-hps-files/scripts/arc/run-uboot-gate.sh
#   # or: ./scripts/arc/run-uboot-gate.sh  (after install syncs scripts/arc/)
set -euo pipefail

WS="${WS:-${HOTEL:?set HOTEL or WS}/km-simics}"
BUILD="${BUILD:-${SIMICS_VERSION:-}}"
if [[ -z "${KM_HPS:-}" ]]; then
  [[ -n "$BUILD" ]] || { echo "ERROR: set KM_HPS or BUILD/SIMICS_VERSION" >&2; exit 1; }
  KM_HPS="$WS/$BUILD"
fi
export KM_HPS
export KM_CI_USE_ARC="${KM_CI_USE_ARC:-1}"
export KM_ARTIFACT_CACHE="${KM_ARTIFACT_CACHE:-$WS/cache/KM}"

GATE="$KM_HPS/scripts/km-ci/run-gate.sh"
[[ -x "$GATE" || -f "$GATE" ]] || {
  echo "ERROR: missing $GATE — run install-extra-modules / setup first" >&2
  exit 1
}

echo "[arc-gate] KM_HPS=$KM_HPS KM_CI_USE_ARC=$KM_CI_USE_ARC"
exec bash "$GATE" "$@"
