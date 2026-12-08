# ARC helpers for KM OSBV Simics

See [`../../docs/ARC/KM-OSBV-Simics-ARC-Setup.md`](../../docs/ARC/KM-OSBV-Simics-ARC-Setup.md).

Quick path (on ARC host, `bash`):

```bash
export WS=$HOTEL/km-simics
MODELS=$WS/osv-km-simics-models
eval "$($MODELS/km-hps-files/scripts/arc/select-simics-main.sh latest --export --register)"
$MODELS/km-hps-files/scripts/arc/init-workspace.sh
$MODELS/km-hps-files/scripts/arc/install-extra-modules.sh
$MODELS/km-hps-files/scripts/arc/stage-osbv.sh
cd "$WS/$BUILD" && ./scripts/arc_run-osbv-smp.sh
```
