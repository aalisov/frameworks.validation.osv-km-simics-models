# Copyright (C) 2026
"""KM OSBV board hooks for KM DFD PIO banks.

Call from km-universal-board-comp (or equivalent):

    # in add_objects():
    from simmod.km_dfd.board_hooks import add_km_dfd
    add_km_dfd(
        self,
        h2f_base=self.km_dfd_h2f_base.val,
        lwh2f_base=self.km_dfd_lwh2f_base.val,
    )

    # in component.post_instantiate():
    from simmod.km_dfd.board_hooks import wire_km_dfd
    wire_km_dfd(
        self._up,
        h2f_base=self._up.km_dfd_h2f_base.val,
        lwh2f_base=self._up.km_dfd_lwh2f_base.val,
    )
"""

from __future__ import annotations

import simics

DEFAULT_H2F_BASE = 0x40001000
DEFAULT_H2F_SIZE = 0x1000
DEFAULT_LWH2F_BASE = 0x20001000
DEFAULT_LWH2F_SIZE = 0x1000
DEFAULT_SLOT = "km_dfd_0"

# See vsip_memsrc.board_hooks: CPU path is cpu_mem → bt_mem → CCU, and the
# APU cores also issue Non-Secure aliases with bit 63 set.
NS = 1 << 63


def add_km_dfd(
    board,
    slot: str = DEFAULT_SLOT,
    h2f_base: int = DEFAULT_H2F_BASE,
    h2f_size: int = DEFAULT_H2F_SIZE,
    lwh2f_base: int = DEFAULT_LWH2F_BASE,
    lwh2f_size: int = DEFAULT_LWH2F_SIZE,
):
    """Instantiate km_dfd_comp on a board component."""
    board.add_component(
        slot,
        "km_dfd_comp",
        [
            ["h2f_base", h2f_base],
            ["h2f_size", h2f_size],
            ["lwh2f_base", lwh2f_base],
            ["lwh2f_size", lwh2f_size],
        ],
    )


def _overlay_range(mem_space, base: int, obj, size: int) -> None:
    """Replace a subrange inside an existing map entry, preserving the rest."""
    end = base + size
    entries = [list(e) for e in (mem_space.map or [])]
    hosts = [e for e in entries if e[4] and e[0] <= base and end <= e[0] + e[4]]

    if len(hosts) != 1:
        entries.append([base, obj, 0, 0, size])
        mem_space.map = entries
        return

    host = hosts[0]
    host_base = host[0]
    host_len = host[4]
    host_off = host[3]
    host_end = host_base + host_len
    replacement = []

    if base > host_base:
        lo = list(host)
        lo[4] = base - host_base
        replacement.append(lo)

    mid = list(host)
    mid[0] = base
    mid[1] = obj
    mid[2] = 0
    mid[3] = 0
    mid[4] = size
    replacement.append(mid)

    if end < host_end:
        hi = list(host)
        hi[0] = end
        hi[3] = host_off + (end - host_base)
        hi[4] = host_end - end
        replacement.append(hi)

    new_map = []
    replaced = False
    for entry in entries:
        if entry is host and not replaced:
            new_map.extend(replacement)
            replaced = True
        else:
            new_map.append(entry)
    mem_space.map = new_map


def _overlay_s_ns(mem_space, base: int, obj, size: int) -> None:
    _overlay_range(mem_space, base, obj, size)
    _overlay_range(mem_space, base | NS, obj, size)


def wire_km_dfd(
    board,
    slot: str = DEFAULT_SLOT,
    h2f_base: int = DEFAULT_H2F_BASE,
    h2f_size: int = DEFAULT_H2F_SIZE,
    lwh2f_base: int = DEFAULT_LWH2F_BASE,
    lwh2f_size: int = DEFAULT_LWH2F_SIZE,
    bt_mem_path: str = "fpga.hps.apu.bt_mem",
    phys_mem_path: str = "fpga.hps.apu.phys_mem",
) -> None:
    """Map KM DFD H2F/LWH2F PIO banks onto bt_mem and phys_mem."""
    h2f_mmio = board.get_slot(f"{slot}.h2f_mmio")
    lwh2f_mmio = board.get_slot(f"{slot}.lwh2f_mmio")

    bt_mem = board.get_slot(bt_mem_path)
    _overlay_s_ns(bt_mem, h2f_base, h2f_mmio, h2f_size)
    _overlay_s_ns(bt_mem, lwh2f_base, lwh2f_mmio, lwh2f_size)

    phys_mem = board.get_slot(phys_mem_path)
    _overlay_s_ns(phys_mem, h2f_base, h2f_mmio, h2f_size)
    _overlay_s_ns(phys_mem, lwh2f_base, lwh2f_mmio, lwh2f_size)

    simics.SIM_log_info(
        3,
        board.obj,
        0,
        f"Mapped KM DFD H2F@0x{h2f_base:x}+0x{h2f_size:x} "
        f"LWH2F@0x{lwh2f_base:x}+0x{lwh2f_size:x} on {bt_mem_path} (+ phys_mem)",
    )
