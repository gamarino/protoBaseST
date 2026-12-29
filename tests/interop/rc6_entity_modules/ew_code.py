"""The registry module ``ew_code`` (no dependencies) of the refusal audit of phase 5, Task 19 (fix round 1): a
module whose code resolves an intent's name to something else than the intent its catalog describes. Its Smalltalk
version is in tests/fixtures/modules/entity_fixtures.st.

- ``ew.CodeBox``: a required ``label``; the intent ``label_of`` (the label), which the module's own registry
  extension of ``ew.CodeBox`` shadows with the plain value ``"v2"``. A plain registry attribute contributes nothing to
  the semantic catalog, so the install stores the intent; a read of ``label_of`` then resolves to a ``str``, and rc6
  refuses it (entities.py:1303).
"""
from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Field, intent

ew_code = module("ew_code")


class CodeBox(DBObject):
    __type_name__ = "ew.CodeBox"
    __registry_module__ = "ew_code"
    label = Field(str, required=True)

    @intent(meaning="Answer the label")
    def label_of(self):
        return self.label


@ew_code.extends("ew.CodeBox")
class CodeBoxPlain:
    label_of = "v2"
