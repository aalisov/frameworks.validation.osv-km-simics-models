#!/bin/bash
# KM DFD Phase 2: prove synthetic capture/observe via PIO only (no ETF/TPIU).
# Requires: devmem2, km-dfd mapped at 0x40001000 (Simics km-dfd model).
set -eu

H2F=0x40001000
LWH=0x20001000

rd() { devmem2 "$1" w 2>/dev/null | awk -F': ' '/Read at address/{print $NF; exit}'; }
wr() { devmem2 "$1" w "$2" >/dev/null; }

hex() { printf '0x%x' "$1"; }

fail() { echo "FAIL: $*"; exit 1; }
ok()   { echo "OK: $*"; }

echo "=== KM DFD Phase 2 capture/observe smoke ==="

# Ensure capture enable (bit0)
wr $((H2F + 0x310)) 0x1
ctrl=$(rd $((H2F + 0x310)))
[ "$ctrl" = "0x1" ] || [ "$ctrl" = "0x00000001" ] || fail "cap_ctrl=$ctrl (want 1)"
ok "cap_ctrl enabled"

# Flush any leftover records
wr $((H2F + 0x2e0)) 0x1
status=$(rd $((H2F + 0x300)))
len=$(( (status >> 8) & 0xff ))
[ "$len" -eq 0 ] || fail "FIFO not empty after flush (status=$status)"
ok "FIFO flushed"

# Stimulate: H2F doorbell, JTAG ack0, CTI rising bit0 (force 0→1 for edge)
wr $((H2F + 0xb0)) 0x0
wr $((H2F + 0x20)) 0x1
wr $((H2F + 0x40)) 0x1
wr $((H2F + 0xb0)) 0x1

status=$(rd $((H2F + 0x300)))
valid=$(( status & 1 ))
len=$(( (status >> 8) & 0xff ))
[ "$valid" -eq 1 ] || fail "cap_status valid=0 after stim (status=$status)"
[ "$len" -ge 3 ] || fail "expected >=3 records, got len=$len (status=$status)"
ok "capture filled len=$len status=$status"

# Pop all records; first should carry a source_id in [31:28]
pops=0
while [ "$(( $(rd $((H2F + 0x300))) & 1 ))" -eq 1 ]; do
	data=$(rd $((H2F + 0x2f0)))
	data_n=$((data))
	src=$(( (data_n >> 28) & 0xf ))
	tag=$(( (data_n >> 24) & 0xf ))
	ts=$(( data_n & 0xfff ))
	echo "  record[$pops]: pkt=$data source_id=$src tag=$tag ts=$(hex $ts)"
	[ "$src" -le 6 ] || fail "unexpected source_id=$src"
	wr $((H2F + 0x330)) 0x1
	pops=$((pops + 1))
	[ "$pops" -lt 32 ] || fail "pop runaway"
done
[ "$pops" -ge 3 ] || fail "only popped $pops records"
ok "popped $pops synthetic ATB records via PIO"

# Counters moved on stim; clear and confirm
pkt3=$(rd $((H2F + 0x160)))
[ "$((pkt3))" -ge 1 ] || fail "f2atb_pkt_cnt[3] (H2F doorbell) still 0"
wr $((H2F + 0x1b0)) 0xfff
wr $((H2F + 0x290)) 0xfff
[ "$(rd $((H2F + 0x130)))" = "0x0" ] || [ "$(rd $((H2F + 0x130)))" = "0x00000000" ] \
	|| fail "pkt_cnt[0] not cleared"
ok "counters cleared"

# LWH2F doorbell alias also produces a record
wr $((LWH + 0x00)) 0x1
status=$(rd $((H2F + 0x300)))
[ "$((status & 1))" -eq 1 ] || fail "no capture after LWH2F doorbell"
data=$(rd $((H2F + 0x2f0)))
src=$(( (data >> 28) & 0xf ))
[ "$src" -eq 2 ] || fail "LWH2F record source_id=$src (want 2)"
wr $((H2F + 0x330)) 0x1
ok "LWH2F doorbell → source_id=2"

echo
echo "PASS: DFD observe path works via PIO only (no ETF/TPIU)"
exit 0
