#!/bin/bash
# Dump GMAC/EMAC MMIO from the live device tree via devmem2.
#
# Usage:
#   dump-eth-regs.sh 0|1|2
#
# Resolves gmacN / emacN / aliases (ethernetN, gmacN) under
# /sys/firmware/devicetree/base (or /proc/device-tree). Does not use
# Linux netdev names (eth0, …) — those are not stable.
#
# BusyBox-friendly (no GNU head -1 / od -An -tu1).
# Requires: bash, dd, find; hexdump or BusyBox od -b; devmem2 or busybox devmem.

set -eu

usage() {
	echo "Usage: $0 0|1|2   # dump gmac0 / gmac1 / gmac2 registers" >&2
	exit 1
}

[ $# -eq 1 ] || usage
case "$1" in
0 | 1 | 2) IDX="$1" ;;
*) usage ;;
esac

DT_BASE=""
for d in /sys/firmware/devicetree/base /proc/device-tree; do
	if [ -d "$d" ]; then
		DT_BASE="$d"
		break
	fi
done
[ -n "$DT_BASE" ] || {
	echo "ERROR: no device-tree sysfs" >&2
	exit 1
}

# Read 4 big-endian bytes → decimal (BusyBox-safe).
read_be_u32() {
	local f="$1" off="$2" hex line
	if command -v hexdump >/dev/null 2>&1; then
		hex=$(dd if="$f" bs=1 skip="$off" count=4 2>/dev/null | hexdump -v -e '1/1 "%02x"')
		[ "${#hex}" -eq 8 ] || return 1
		echo $((16#$hex))
		return 0
	fi
	# BusyBox od: -b = octal bytes (no GNU -An/-tu1)
	line=$(dd if="$f" bs=1 skip="$off" count=4 2>/dev/null | od -v -b)
	# e.g. "0000000 015 032 000 000"
	# shellcheck disable=SC2086
	set -- $line
	shift # drop address column
	[ $# -ge 4 ] || return 1
	echo $((((8#$1) << 24) | ((8#$2) << 16) | ((8#$3) << 8) | (8#$4)))
}

read_cells() {
	local f="$1" off="$2" n="$3" hi lo
	if [ "$n" -eq 1 ]; then
		read_be_u32 "$f" "$off"
		return
	fi
	if [ "$n" -eq 2 ]; then
		hi=$(read_be_u32 "$f" "$off") || return 1
		lo=$(read_be_u32 "$f" "$((off + 4))") || return 1
		echo $(((hi << 32) | lo))
		return
	fi
	return 1
}

prop_u32() {
	[ -f "$1/$2" ] || return 1
	read_be_u32 "$1/$2" 0
}

ancestor_cells() {
	local n="$1" ac sc
	while [ -n "$n" ] && [ "$n" != "$DT_BASE" ] && [ "$n" != "/" ]; do
		n=$(dirname "$n")
		ac=$(prop_u32 "$n" "#address-cells" 2>/dev/null || true)
		sc=$(prop_u32 "$n" "#size-cells" 2>/dev/null || true)
		if [ -n "${ac:-}" ] && [ -n "${sc:-}" ]; then
			echo "$ac $sc"
			return 0
		fi
	done
	ac=$(prop_u32 "$DT_BASE" "#address-cells" 2>/dev/null || echo 1)
	sc=$(prop_u32 "$DT_BASE" "#size-cells" 2>/dev/null || echo 1)
	echo "$ac $sc"
}

parse_reg0() {
	local node="$1" regf="$1/reg" ac sc base size
	[ -f "$regf" ] || return 1
	# shellcheck disable=SC2046
	set -- $(ancestor_cells "$node")
	ac=$1
	sc=$2
	base=$(read_cells "$regf" 0 "$ac") || return 1
	size=$(read_cells "$regf" "$((ac * 4))" "$sc") || return 1
	echo "$base $size"
}

alias_target() {
	local name="$1" f="$DT_BASE/aliases/$name" path
	[ -f "$f" ] || return 1
	path=$(tr -d '\0' <"$f")
	path=${path#/}
	[ -d "$DT_BASE/$path" ] || return 1
	echo "$DT_BASE/$path"
}

resolve_gmac() {
	local n="$1" node

	for node in \
		$(alias_target "gmac${n}" 2>/dev/null || true) \
		$(alias_target "emac${n}" 2>/dev/null || true) \
		$(alias_target "ethernet${n}" 2>/dev/null || true); do
		[ -d "$node" ] && [ -f "$node/reg" ] && {
			echo "$node"
			return 0
		}
	done

	node=$(find "$DT_BASE" \( \
		-type d -name "gmac${n}" -o \
		-type d -name "emac${n}" -o \
		-type d -name "gmac@${n}" -o \
		-type d -name "emac@${n}" \
		\) 2>/dev/null | head -n 1)
	if [ -n "${node:-}" ] && [ -f "$node/reg" ]; then
		echo "$node"
		return 0
	fi

	node=$(find "$DT_BASE" -type d -name 'ethernet@*' 2>/dev/null | sort | sed -n "$((n + 1))p")
	if [ -n "${node:-}" ] && [ -f "$node/reg" ]; then
		echo "$node"
		return 0
	fi

	return 1
}

read_word() {
	local addr="$1"
	if command -v devmem2 >/dev/null 2>&1; then
		devmem2 "$addr" w 2>/dev/null | awk -F': ' '/Value at address|Read at address/{print $NF; exit}'
		return
	fi
	if command -v devmem >/dev/null 2>&1; then
		devmem "$addr" 32
		return
	fi
	echo "ERROR: need devmem2 or busybox devmem" >&2
	return 1
}

NODE=$(resolve_gmac "$IDX") || {
	echo "ERROR: gmac${IDX} not found in device tree" >&2
	exit 1
}

REGS=$(parse_reg0 "$NODE") || {
	echo "ERROR: cannot parse reg for $NODE" >&2
	exit 1
}
# shellcheck disable=SC2086
set -- $REGS
BASE=$1
SIZE=$2

echo "gmac${IDX}: ${NODE#"$DT_BASE"/}"
echo "reg: base=0x$(printf '%x' "$BASE") size=0x$(printf '%x' "$SIZE")"
if [ -f "$NODE/compatible" ]; then
	echo -n "compatible: "
	tr '\0' ' ' <"$NODE/compatible"
	echo
fi
if [ -f "$NODE/status" ]; then
	echo -n "status: "
	tr -d '\0' <"$NODE/status"
	echo
fi
echo "---"

addr=$BASE
end=$((BASE + SIZE))
while [ "$addr" -lt "$end" ]; do
	printf "0x%08x: %s\n" "$addr" "$(read_word "$addr")"
	addr=$((addr + 4))
done
