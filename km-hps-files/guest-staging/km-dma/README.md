# KM `pve-gen-dma-pattern` (staging)

Updated generator for the KM fabric map. Test on a running guest before merging into `fpga-sut-hps`.

## Aliases

| Key | osv-query name | Size (buffer math) |
|-----|----------------|--------------------|
| ocram | `sram@0` | `0x7F000` (OCRAM `0x80000` − page) |
| lwh2f | `lwh2f-mem@18100000` | `0x40000` |
| h2f | `h2f-mem@40010000` | `0x40000` |
| dram0 / dram1 | `g0-dram` / `g1-dram` | `0x26D0000` / `0x1130000` |

Requires DT/overlay nodes for fabric RAMs + `allocate_mem_targets -A` (`mem=968M`) for g0/g1.

## On the guest

```bash
# copy this directory onto the board, then:
cd /tmp/km-dma   # or wherever you placed it
chmod +x pve-gen-dma-pattern
# optional: preview
DRY_RUN=1 ./pve-gen-dma-pattern | head

rm -f dma-stress_*.cfg
./pve-gen-dma-pattern

# smoke one small transfer (dma0 and dma1)
osv-query -gv | grep -E 'sram@0|lwh2f-mem@18100000|h2f-mem@40010000|g0-dram|g1-dram'
supersmasher -c dma-stress_src-g0-dram_dst-g1-dram_dev-0_channels-1_size-4096.cfg -t 30
supersmasher -c dma-stress_src-g0-dram_dst-g1-dram_dev-1_channels-1_size-4096.cfg -t 30
```

`dma-cfg.tmplt` must sit next to the script (already included here).
