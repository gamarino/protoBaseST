"""The registry module ``acme_org_reader`` (depends on ``erp_model``, rc6's examples/tutorial/erp_model.py), for
py_rc6_registry_reads.py (phase 3, final fix wave, finding L274): a computed attribute of erp.Person, ``org_label``,
whose expression reads ``company``, a name a later rename migration turns into an alias of ``organisation``. Read
on a person whose record holds nothing under the storage key, rc6's migrated-names hook answers
``getattr(record, "organisation")``. Its Smalltalk version is in tests/unit/registry_method_reads.st.
"""
from proto_db.registry import module
from proto_db.semantic import Computed, Extension

acme_org_reader = module("acme_org_reader", depends=("erp_model",))


class OrgReader(Extension):
    __extends__ = "erp.Person"
    __registry_module__ = "acme_org_reader"
    org_label = Computed("company")
