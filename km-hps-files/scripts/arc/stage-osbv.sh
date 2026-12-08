#!/usr/bin/env bash
# Stage OSBV artifacts from the web share into $PROJ/images/osbv.
#
# Env: WS, BUILD/SIMICS_VERSION, KM_OSBV_FROM, KM_OSBV_DATE
set -euo pipefail

WS="${WS:-${HOTEL:?set HOTEL or WS}/km-simics}"
BUILD="${BUILD:-${SIMICS_VERSION:?set BUILD or SIMICS_VERSION}}"
PROJ="${PROJ:-$WS/$BUILD}"
FROM="${KM_OSBV_FROM:-http://alisubun1.sj.altera.com/osbv-yo/KM}"
DATE="${KM_OSBV_DATE:-latest}"

export KM_ARTIFACT_CACHE="${KM_ARTIFACT_CACHE:-$WS/cache/KM}"
mkdir -p "$KM_ARTIFACT_CACHE"

STAGE="$PROJ/scripts/stage-artifact.sh"
[[ -x "$STAGE" ]] || { echo "ERROR: missing $STAGE (run install-extra-modules first)" >&2; exit 1; }

cd "$PROJ"
echo "[stage] KM_ARTIFACT_CACHE=$KM_ARTIFACT_CACHE"
echo "[stage] from=$FROM date=$DATE"
"$STAGE" osbv --from "$FROM" --date "$DATE"
ls -la "$PROJ/images/osbv" | head
