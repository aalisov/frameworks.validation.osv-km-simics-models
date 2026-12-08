#!/usr/bin/env bash
# ARC wrapper for run-osbv-smp.sh.
# Outside an arc resource shell, re-exec under: arc shell --local $RES
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

load_ini() {
  local f="$1"
  [[ -f "$f" ]] || return 0
  local k v
  while IFS='=' read -r k v || [[ -n "${k:-}" ]]; do
    [[ -z "${k:-}" || "$k" =~ ^[[:space:]]*# ]] && continue
    k="${k%%[[:space:]]*}"
    v="${v%%$'\r'}"
    case "$k" in
      SIMICS_VERSION) BUILD="${BUILD:-$v}" ;;
      SIMICS_RESOURCE) RES="${RES:-$v}" ;;
    esac
  done < "$f"
}

# Hotel layout: $WS/config.ini next to $WS/$BUILD/
load_ini "$(dirname "$ROOT")/config.ini"
load_ini "$ROOT/config.ini"

BUILD="${SIMICS_VERSION:-${BUILD:-}}"
RES="${SIMICS_RESOURCE:-${RES:-}}"

if [[ -z "$RES" ]]; then
  if [[ -n "$BUILD" ]]; then
    RES="fpga_simics_test/main/${BUILD}"
  else
    if [[ -f "$ROOT/local-env-main.sh" ]]; then
      # shellcheck disable=SC1091
      source "$ROOT/local-env-main.sh" || true
    fi
    if [[ "${SIMICS_BASE:-}${SIMICS_FPGA_ROOT:-}" =~ /fpga_simics_test/main/([0-9]+)/ ]]; then
      BUILD="${BASH_REMATCH[1]}"
      RES="fpga_simics_test/main/${BUILD}"
    else
      echo "ERROR: set SIMICS_RESOURCE or SIMICS_VERSION/BUILD (see docs/ARC/KM-OSBV-Simics-ARC-Setup.md)" >&2
      exit 1
    fi
  fi
fi

if [[ -z "${FPGA_SIMICS_ROOT:-}" ]]; then
  exec arc shell --local "$RES" -- "$ROOT/scripts/arc_run-osbv-smp.sh" "$@"
fi
exec "$ROOT/scripts/run-osbv-smp.sh" "$@"
