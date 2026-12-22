"""The registry module ``acme_vt_holder`` (depends on ``acme_vt``, rc6's tests/unit/semantic_modules/
acme_valid_time.py), for py_rc6_registry_reads.py (phase 3, final fix wave, findings L131 and L150): the entity
``acme.vt.Holder`` with a many-to-one relation ``list`` to an ``acme.vt.PriceList`` and the computed attribute
``list_total`` (``list.price_total``), which the code registry resolves and which reads the maintained aggregate
``price_total`` of the price list. Its Smalltalk version is in tests/unit/registry_method_reads.st.
"""
from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Computed, Field, Relation

acme_vt_holder = module("acme_vt_holder", depends=("acme_vt",))


class Holder(DBObject):
    __type_name__ = "acme.vt.Holder"
    __registry_module__ = "acme_vt_holder"
    name = Field(str)
    list = Relation("acme.vt.PriceList", cardinality="many-to-one", inverse="holders")
    list_total = Computed("list.price_total")
