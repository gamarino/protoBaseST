"""The registry module ``res_label`` (depends on ``res_model``): see res_model.py."""
from proto_db.registry import module
from proto_db.semantic import Enum, Extension, Field

import res_model  # noqa: F401  (registers the module this one depends on)

res_label = module("res_label", depends=("res_model",))


class OrderLabel(Extension):
    __extends__ = "res.Order"
    state = Field(Enum("open", "confirmed"), label="State")
