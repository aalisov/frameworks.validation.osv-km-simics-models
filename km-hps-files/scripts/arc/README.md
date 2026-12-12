# ARC helpers for KM OSBV Simics

See [`../../docs/ARC/KM-OSBV-Simics-ARC-Setup.md`](../../docs/ARC/KM-OSBV-Simics-ARC-Setup.md).

Quick path (on ARC host, `bash`):

```bash
export WS=$HOTEL/km-simics
mkdir -p "$WS"
curl -fsSL http://alisubun1.sj.altera.com/osbv-yo/KM/latest/simics-models/fetch-simics-models.sh \
  | bash -s -- --from http://alisubun1.sj.altera.com/osbv-yo/KM --date latest --ws "$WS"
MODELS=$WS/osv-km-simics-models
eval "$($MODELS/km-hps-files/scripts/arc/select-simics-main.sh latest --export --register)"
$MODELS/km-hps-files/scripts/arc/init-workspace.sh
$MODELS/km-hps-files/scripts/arc/install-extra-modules.sh
$MODELS/km-hps-files/scripts/arc/stage-osbv.sh
cd "$WS/$BUILD"
./scripts/host/make-km-usb-fat-images.sh
./scripts/arc_run-osbv-smp.sh
# U-Boot: ./scripts/arc_run-osbv-smp.sh create_hps_eth0_network=TRUE stop_at_uboot=TRUE
```

USB gadget / USBIP (after stage + install). Skip `arc_run-osbv-smp-usb-boot.sh` on current published kit (WIC ≫ 128 MiB `usb3_disk`):

```bash
cd "$WS/$BUILD"
./scripts/arc_run-osbv-smp-usb31-device.sh
./scripts/arc_run-osbv-smp-usb31-usbip.sh
```
