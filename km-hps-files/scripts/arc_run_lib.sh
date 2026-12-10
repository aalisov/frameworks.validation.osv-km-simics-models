#!/usr/bin/env bash
# Shared helpers for arc_run-*.sh wrappers (sourced, not executed).
# Resolves ARC resource and re-execs under: arc shell --local $RES

_arc_run_load_ini() {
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

# Resolve RES into the caller's environment. ROOT = Simics project dir.
_arc_run_resolve_res() {
  local ROOT="${1:?}"
  BUILD="${SIMICS_VERSION:-${BUILD:-}}"
  RES="${SIMICS_RESOURCE:-${RES:-}}"

  _arc_run_load_ini "$(dirname "$ROOT")/config.ini"
  _arc_run_load_ini "$ROOT/config.ini"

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
        return 1
      fi
    fi
  fi
  export BUILD RES
}

# Usage: _arc_run_main <inner-script-basename> "$@"
# ROOT derived from caller script path (…/scripts/arc_run-….sh → project).
_arc_run_main() {
  local inner="${1:?}"
  shift
  local SELF ROOT
  SELF="$(cd "$(dirname "${BASH_SOURCE[1]}")" && pwd)"
  ROOT="$(cd "$SELF/.." && pwd)"

  _arc_run_resolve_res "$ROOT" || exit 1

  if [[ -z "${FPGA_SIMICS_ROOT:-}" ]]; then
    exec arc shell --local "$RES" -- "$ROOT/scripts/$(basename "${BASH_SOURCE[1]}")" "$@"
  fi

  local target="$ROOT/scripts/$inner"
  [[ -x "$target" || -f "$target" ]] || {
    echo "ERROR: missing runner $target" >&2
    exit 1
  }
  exec "$target" "$@"
}
