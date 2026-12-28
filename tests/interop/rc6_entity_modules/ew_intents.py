"""The registry module ``ew_intents`` (depends on ``ew_base``) of the entity-write tests of phase 5, Task 11 (fix
round 1): intents whose result is the receiver or a record of the receiver's class, which ``Operations.invoke``
answers as the target's current version (rc6 entities.py:2132), and one whose result is a plain value. Its Smalltalk
version is in tests/fixtures/modules/entity_fixtures.st: ``itself`` and ``its_record`` there answer the intent's
context and its record, both the receiver ``self`` here.

- ``ew.Box``: a required ``label`` and ``qty`` (an int, default 0); the intents ``itself`` and ``its_record``
  (``return self``), ``unchanged`` (``self.with_()``), ``bumped`` (``self.with_(qty=self.qty + 1)``) and
  ``label_of`` (``self.label``).
"""
from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Field, intent

ew_intents = module("ew_intents", depends=("ew_base",))


class Box(DBObject):
    __type_name__ = "ew.Box"
    __registry_module__ = "ew_intents"
    label = Field(str, required=True)
    qty = Field(int, default=0)

    @intent(meaning="Answer the receiver")
    def itself(self):
        return self

    @intent(meaning="Answer the receiver's record")
    def its_record(self):
        return self

    @intent(meaning="Answer a new record of the receiver's class, unchanged")
    def unchanged(self):
        return self.with_()

    @intent(meaning="Answer a new record with one more in qty")
    def bumped(self):
        return self.with_(qty=self.qty + 1)

    @intent(meaning="Answer the label")
    def label_of(self):
        return self.label
