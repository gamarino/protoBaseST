"""The registry module ``acme_half_method`` (depends on ``acme_half_surface``), for py_rc6_registry_reads.py (phase
3, final fix wave, finding L275): two methods of acme.sales.Customer that read, in their bodies, names a
``change_type`` migration moved under a storage key. ``half_of`` reads the computed ``half`` (``surface / 2``,
acme_ill_kinded.py HalfSurface), which reads ``surface``; ``surface_of`` reads ``surface`` itself. Its Smalltalk
version is in tests/unit/registry_method_reads.st.
"""
from proto_db.registry import module
from proto_db.semantic import Extension

acme_half_method = module("acme_half_method", depends=("acme_half_surface",))


class HalfMethod(Extension):
    __extends__ = "acme.sales.Customer"
    __registry_module__ = "acme_half_method"

    def half_of(self):
        return self.half

    def surface_of(self):
        return self.surface
