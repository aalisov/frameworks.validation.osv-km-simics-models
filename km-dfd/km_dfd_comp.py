# Copyright (C) 2026
# KM DFD Simics component (H2F + LWH2F PIO spaces).

import simics
from comp import StandardConnectorComponent, SimpleConfigAttribute
from simmod.generic_connectors.connectors import FPGASoCBridgeMemUpConnector


class km_dfd_comp(StandardConnectorComponent):
    """KM DFD PIO banks on H2F/LWH2F."""

    _class_desc = "KM DFD PIO component"
    _help_categories = ()

    class basename(StandardConnectorComponent.basename):
        val = "km_dfd"

    class h2f_base(SimpleConfigAttribute(0x40001000, "i", simics.Sim_Attr_Optional)):
        """Base address for KM DFD H2F PIOs."""

    class h2f_size(SimpleConfigAttribute(0x1000, "i", simics.Sim_Attr_Optional)):
        """Mapped size for KM DFD H2F PIOs."""

    class lwh2f_base(SimpleConfigAttribute(0x20001000, "i", simics.Sim_Attr_Optional)):
        """Base address for KM DFD LWH2F PIOs."""

    class lwh2f_size(SimpleConfigAttribute(0x1000, "i", simics.Sim_Attr_Optional)):
        """Mapped size for KM DFD LWH2F PIOs."""

    def setup(self):
        StandardConnectorComponent.setup(self)
        if not self.instantiated.val:
            self.add_objects()
        self.add_connectors()

    def add_objects(self):
        h2f_mmio = self.add_pre_obj("h2f_mmio", "memory-space")
        lwh2f_mmio = self.add_pre_obj("lwh2f_mmio", "memory-space")
        dev = self.add_pre_obj("dev", "km_dfd")

        h2f_mmio.map = [
            [0x0000, [dev, "h2f"], 0, 0, self.h2f_size.val],
        ]
        lwh2f_mmio.map = [
            [0x0000, [dev, "lwh2f"], 0, 0, self.lwh2f_size.val],
        ]

    def add_connectors(self):
        self.add_connector("h2f_mmio_conn", FPGASoCBridgeMemUpConnector("h2f_mmio"))
        self.add_connector("lwh2f_mmio_conn", FPGASoCBridgeMemUpConnector("lwh2f_mmio"))
