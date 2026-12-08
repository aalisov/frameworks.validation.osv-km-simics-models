#!/usr/bin/env bash
# Resolve fpga_simics_test/main/<BUILD> on disk and optionally register the ARC resource.
#
#   select-simics-main.sh                     # latest on disk
#   select-simics-main.sh 7448                # specific build
#   select-simics-main.sh latest --export
#   select-simics-main.sh 7448 --register
set -euo pipefail

DEPLOY="${FPGA_SIMICS_DEPLOY:-/p/psg/swip/simics_models_1/fpga_simics_test/main}"
BUILD_ARG="latest"
DO_EXPORT=0
DO_REGISTER=0

for a in "$@"; do
  case "$a" in
    --export) DO_EXPORT=1 ;;
    --register) DO_REGISTER=1 ;;
    -h|--help)
      sed -n '2,10p' "$0"
      exit 0
      ;;
    latest|[0-9]*) BUILD_ARG="$a" ;;
    *)
      echo "ERROR: unknown arg: $a" >&2
      exit 1
      ;;
  esac
done

if [[ "$BUILD_ARG" == "latest" ]]; then
  BUILD=$(ls -1 "$DEPLOY" | grep -E '^[0-9]+$' | sort -n | tail -1)
  [[ -n "$BUILD" ]] || { echo "ERROR: no builds under $DEPLOY" >&2; exit 1; }
else
  BUILD="$BUILD_ARG"
fi

RES="fpga_simics_test/main/${BUILD}"
ROOT="$DEPLOY/${BUILD}/linux64/simics"
[[ -d "$ROOT" ]] || { echo "ERROR: missing $ROOT" >&2; exit 1; }

if [[ -e "$ROOT/simics" ]]; then
  SIMICS_BASE="$(readlink -f "$ROOT/simics")"
else
  SIMICS_BASE=$(ls -1d "$ROOT"/simics-7.* 2>/dev/null | sort -V | tail -1 || true)
fi
[[ -n "${SIMICS_BASE:-}" && -d "$SIMICS_BASE" ]] || {
  echo "ERROR: cannot resolve simics package under $ROOT" >&2
  exit 1
}
SIMICS_VER=$(basename "$SIMICS_BASE")

if [[ $DO_REGISTER -eq 1 ]]; then
  if arc resource "$RES" >/dev/null 2>&1; then
    echo "[select] resource already exists: $RES" >&2
  else
    echo "[select] registering $RES ..." >&2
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
fi

if [[ $DO_EXPORT -eq 1 ]]; then
  printf 'export BUILD=%q\n' "$BUILD"
  printf 'export RES=%q\n' "$RES"
  printf 'export ROOT=%q\n' "$ROOT"
  printf 'export SIMICS_BASE=%q\n' "$SIMICS_BASE"
  printf 'export SIMICS_VERSION=%q\n' "$BUILD"
  printf 'export SIMICS_RESOURCE=%q\n' "$RES"
else
  echo "BUILD=$BUILD"
  echo "RES=$RES"
  echo "ROOT=$ROOT"
  echo "SIMICS_BASE=$SIMICS_BASE"
fi
