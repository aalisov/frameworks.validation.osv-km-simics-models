#!/usr/bin/env bash
# ARC wrapper for run-osbv-smp-usb31-device.sh.
# Outside an arc resource shell, re-exec under: arc shell --local $RES
set -euo pipefail
# shellcheck disable=SC1091
source "$(cd "$(dirname "$0")" && pwd)/arc_run_lib.sh"
_arc_run_main "run-osbv-smp-usb31-device.sh" "$@"
