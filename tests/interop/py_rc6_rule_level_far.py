"""rc6 test_a_rule_level_statement_cannot_raise_an_uncheckable_rule_to_a_checked_level (tests/unit/test_semantic_rules.py),
as data (phase 5, Task 12): proto_db v2.0.0rc6's check_statement over the model _far_model builds (an operational rule
t.T.far that reads another entity through a role), for each statement the test checks, prints one JSON line:
[level, status, null when accepted or the refusal's text].

Usage: python py_rc6_rule_level_far.py (the rc6 venv: PY_RC6, PYTHONPATH_RC6, as env_rc6.sh sets them)."""
import json

from proto_db.errors import ProtoValidationError
from proto_db.semantic.statements import check_statement


def far_model(level: str) -> dict:
    return {"modules": {}, "module_set": [], "entities": {"t.T": {
        "type_name": "t.T", "attributes": [{"name": "other", "target": "t.T", "cardinality": "0..1"}],
        "constraints": [{"name": "far", "scope": "entity", "meaning": "The other one is positive",
                         "expression": {"ast": [">", ["attr", "other", "n"], ["const", 0]]},
                         "enforced": False, "level": level}]}}}


def main() -> int:
    model = far_model("described")
    rows = [(level, status, None) for level in ("warned", "audited") for status in ("proposed", "accepted")]
    rows += [("described", "proposed", None), ("warned", "retracted", "a retraction needs the rule only"),
             ("audited", "retracted", "a retraction needs the rule only")]
    for level, status, reason in rows:
        item = {"kind": "rule_level", "subject": "t.T.far", "value": level, "status": status}
        if reason is not None:
            item["reason"] = reason
        try:
            check_statement(model, item)
            outcome = None
        except ProtoValidationError as error:
            outcome = str(error)
        print(json.dumps([level, status, outcome]))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
