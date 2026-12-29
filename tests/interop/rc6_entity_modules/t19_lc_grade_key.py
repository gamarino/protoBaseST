"""The registry module ``t19_lc_grade_key`` (depends on rc6's ``acme_lc``, tests/unit/semantic_modules/acme_lifecycle.py)
of the refusal audit of phase 5, Task 19 (fix round 1): it gives the stored relationship ``acme.lc.Item`` the key
``("basket", "grade")``, over a field a change of type may have moved (rc6 migrations.py:978). Its Smalltalk version
is in tests/fixtures/modules/entity_fixtures.st.
"""
from proto_db.registry import module
from proto_db.semantic import Extension

t19_lc_grade_key = module("t19_lc_grade_key", depends=("acme_lc",))


class ItemGradeKey(Extension):
    __extends__ = "acme.lc.Item"
    __registry_module__ = "t19_lc_grade_key"
    __key__ = ("basket", "grade")
