# Guest staging for DFD Phase 1–2

## Phase 2 observe smoke (preferred)

```bash
# Host → guest (before image rebuild with km-pve-hps-content r6+):
scp km-dfd-smoke.sh root@GUEST:/tmp/
# Guest:
bash /tmp/km-dfd-smoke.sh
# Expect: PASS: DFD observe path works via PIO only (no ETF/TPIU)
```

Packaged as `/usr/local/pve-hps/bin/km-dfd-smoke.sh` via `km-pve-hps-content`.

Also staged under `km-hps-files/guest-staging/km-dfd/`.

## Phase 1 regstress

Copy into the OSBV guest (before image rebuild), then:

```bash
# On build host (example):
scp km-simics-dfd.dts sample-dfd-regstress-km.cfg dfd-pio.reglist root@GUEST:/tmp/

# On guest:
cpp -nostdinc -C -undef -x assembler-with-cpp /tmp/km-simics-dfd.dts > /tmp/km-simics-dfd.dts.tmp
dtc -O dtb -o /usr/share/socfpga/dtbo/km-simics-dfd.dtbo /tmp/km-simics-dfd.dts.tmp
cp /tmp/sample-dfd-regstress-km.cfg /tmp/dfd-pio.reglist /usr/share/supersmasher/

osvloaddtoverlay km-simics-dfd
osv-query -gv | grep km-dfd
supersmasher -c /usr/share/supersmasher/sample-dfd-regstress-km.cfg
```

Packaged permanently via `km-pve-hps-content` (cfg/reglist/dtbo/smoke) and
`fpga-sut-hps` (`test_configs/km/regstress/dfd.reglist`, `dtbo/km-simics-dfd.dts`).
