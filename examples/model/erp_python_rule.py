"""The registry module ``erp_python_rule``: a computed value of erp.Opportunity defined by a Python function.

Chapter M4 of the model track (docs/tutorial/model/04-what-is-computed.md) reads it, in the database
examples/model/build_python_rule.py writes. Its one attribute, ``python_expected``, states the same rule as
erp_model's ``expected`` (the amount weighted by the chance of winning), but as a Python function rather than
an expression of the model's language. proto_db catalogues a function as Python-only (R276: ``languages:
["python"]``, no expression), so the model can describe the attribute and name where it is defined, while only a
Python process can compute its value. Its Smalltalk version is examples/model/_erp_python_rule.st.
"""
from proto_db.registry import module
from proto_db.semantic import Computed, Extension

import erp_model  # noqa: F401  (registers the module this one depends on)

python_rule = module("erp_python_rule", depends=("erp_model",))


class OpportunityPythonRule(Extension):
    __extends__ = "erp.Opportunity"
    python_expected = Computed(lambda self: self.amount * self.probability, unit="currency:company",
                               meaning="The amount weighted by the chance of winning, computed by a Python function")
