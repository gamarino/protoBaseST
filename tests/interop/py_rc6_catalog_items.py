"""proto_db v2.0.0rc6's answers for hand-built semantic catalogs (plan phase 2, Task 9c, fix round 1;
tests/interop/rc6_catalog_items.sh).

Usage:
    python py_rc6_catalog_items.py OUT

Run with the rc6 venv's Python, PYTHONPATH holding the archive root only (PYTHONPATH_RC6 of env_rc6.sh). It builds
each case's SemanticCatalog in memory and writes OUT, a JSON object::

    {"cases": [{"name": str, "catalog": tree, "answer": {"modules": {module name: item description}}
                                                      or {"refused": {"error": class, "text": str}}}]}

A tree names the records and values both sides build, one node each:

    {"rec": "<type>", "fields": [[name, tree], ...]}    a record of proto_db.catalog.<type>, built unsaved
    {"dict": [[key, tree], ...]}                       a proto_db Dictionary (str keys)
    {"tuple": [tree, ...]}, {"list": [tree, ...]}      a tuple, a FrozenList
    {"map": [[tree, tree], ...]}                       a FrozenDict
    {"str": s}, {"int": "n"}, {"bool": b}, {"nil": null}

The answer is what ``catalog.model.from_atoms`` reads before ``check_model`` (model.py:542-560, mirrored by
``read_without_check`` below, line for line): the modules, each item described by
``proto_db.tools.notation.describe``, or the refusal. For every refused case the script also checks that
``from_atoms`` itself raises the same class and text, so the mirror cannot drift from rc6; a case whose parts all
read is answered by the mirror alone, because ``check_model`` (phase 3, decision P2-16) refuses the small catalogs
built here.
"""
from __future__ import annotations

import json
import sys

sys.dont_write_bytecode = True

from proto_db.catalog import atoms as a  # noqa: E402
from proto_db.catalog import model as m  # noqa: E402
from proto_db.collections.dictionaries import Dictionary  # noqa: E402
from proto_db.errors import ProtoCorruptionError  # noqa: E402
from proto_db.tools import notation  # noqa: E402
from proto_db.values import FrozenDict, FrozenList  # noqa: E402


# -- trees ------------------------------------------------------------------------------------------

def n(x):
    """The tree of a Python value written in the cases: a node as it is, str/int/bool/None as scalars, a tuple as
    a tuple, a list as a FrozenList, a dict as a FrozenDict."""
    if isinstance(x, dict) and len(x) in (1, 2) and set(x) <= {"rec", "fields", "dict", "tuple", "list", "map"}:
        return x
    if x is None:
        return {"nil": None}
    if type(x) is bool:
        return {"bool": x}
    if type(x) is int:
        return {"int": str(x)}
    if type(x) is str:
        return {"str": x}
    if type(x) is tuple:
        return {"tuple": [n(v) for v in x]}
    if type(x) is list:
        return {"list": [n(v) for v in x]}
    if type(x) is dict:
        return {"map": [[n(k), n(v)] for k, v in x.items()]}
    raise TypeError(x)


def R(record_type, **fields):
    return {"rec": record_type, "fields": [[k, n(v)] for k, v in fields.items()]}


def D(**entries):
    return {"dict": [[k, n(v)] for k, v in entries.items()]}


def build(tree):
    if "rec" in tree:
        return getattr(a, tree["rec"])(**{k: build(v) for k, v in tree["fields"]})
    if "dict" in tree:
        out = Dictionary()
        for k, v in tree["dict"]:
            out = out.set_at(k, build(v))
        return out
    if "tuple" in tree:
        return tuple(build(v) for v in tree["tuple"])
    if "list" in tree:
        return FrozenList([build(v) for v in tree["list"]])
    if "map" in tree:
        return FrozenDict({build(k): build(v) for k, v in tree["map"]})
    if "str" in tree:
        return tree["str"]
    if "int" in tree:
        return int(tree["int"])
    if "bool" in tree:
        return tree["bool"]
    if "nil" in tree:
        return None
    raise ValueError(tree)


# -- the cases --------------------------------------------------------------------------------------

def MOD(**f):
    f.setdefault("name", "m")
    f.setdefault("version", "1")
    return R("Module", **f)


def EXT(**f):
    return R("Extension", **{"module": "m", "extends": "m.Thing", **f})


def ATTR(**f):
    return R("Attribute", **{"name": "size", "kind": "field", **f})


def EXPR(tree):
    return R("Expression", ast=tree)


def CAT(module=None, **parts):
    """A catalog whose module 'm' is ``module`` (a MOD() by default), with the parts given replacing the defaults."""
    fields = {"modules": D(m=module if module is not None else MOD()), "module_set": ("m",), "entities": D()}
    fields.update(parts)
    return R("SemanticCatalog", **fields)


def in_ext(element):
    return MOD(extensions=(EXT(elements=(element,)),))


CASES = [
    # The malformed Module records of tests/unit/catalog_module_items.st.
    ("modules a str", CAT(modules="x")),
    ("an entry that is not a Module", CAT(EXT())),
    ("depends a list", CAT(MOD(depends=["base"]))),
    ("depends held as None", CAT(MOD(depends=None))),
    ("an extension that is a str", CAT(MOD(extensions=("x",)))),
    ("an enumeration that is an Extension", CAT(MOD(enumerations=(EXT(),)))),
    ("an element that is a Module", CAT(in_ext(MOD()))),
    ("an entity that is a tuple", CAT(MOD(extensions=(EXT(entity=("a",)),)))),
    ("an entity field that is unknown", CAT(MOD(extensions=(EXT(entity={"colour": "red"}),)))),
    ("entity synonyms a str", CAT(MOD(extensions=(EXT(entity={"synonyms": "x"}),)))),
    ("a label that is a tuple", CAT(in_ext(ATTR(label=("x",))))),
    ("transitions to a list", CAT(in_ext(ATTR(transitions={"a": ["b"]})))),
    ("an expression that is a str", CAT(in_ext(ATTR(expression="x")))),
    ("examples that are not maps", CAT(in_ext(R("Constraint", name="c", scope="attribute",
                                                 expression=EXPR(["attr", "x"]), examples_conforming=(1,))))),
    ("parameters that are lists", CAT(in_ext(R("Intent", name="i", parameters=(["a", "int"],))))),
    ("requires a str", CAT(in_ext(R("Intent", name="i", requires="x")))),
    ("ext a str", CAT(MOD(ext="x"))),
    # The other parts of the catalog, in from_atoms's order (fix round 1).
    ("module_set a list", CAT(module_set=["m"])),
    ("module_set read before modules", CAT(EXT(), module_set=None)),
    ("entities a str", CAT(entities="x")),
    ("an entity that is a Module", CAT(entities=D(t=MOD()))),
    ("an entity attribute that is an Intent", CAT(entities=D(t=R("Entity", type_name="t",
                                                                   attributes=(R("Intent", name="i"),))))),
    ("a relationship role that is an Attribute", CAT(entities=D(t=R("Relationship", type_name="t",
                                                                      roles=(ATTR(),))))),
    ("entities read after modules", CAT(EXT(), entities="x")),
    ("code_entities a str", CAT(code_entities="x")),
    ("code_entities validity a tuple", CAT(code_entities=D(t=R("Entity", type_name="t", validity=("a",))))),
    ("enumerations a str", CAT(enumerations="x")),
    ("an enumeration of the catalog that is a Module", CAT(enumerations=D(E=MOD()))),
    ("code_enumerations a str", CAT(code_enumerations="x")),
    ("ext of the catalog a str", CAT(ext="x")),
    ("ext read last", CAT(ext="x", code_entities="y")),
    # Items rc6 answers (defaults).
    ("required 0, sensitivity internal, indexed false", CAT(in_ext(ATTR(required=0, sensitivity="internal",
                                                                        indexed=False)))),
    ("an entity map at its defaults", CAT(MOD(extensions=(EXT(entity={"kind": "entity", "abstract": False,
                                                                      "synonyms": ()}),)))),
    ("an entity map stating kind relationship", CAT(MOD(extensions=(EXT(entity={"kind": "relationship"}),)))),
    ("a Constraint enforced false", CAT(in_ext(R("Constraint", name="c", scope="attribute", enforced=False,
                                                 expression=EXPR(["attr", "x"]))))),
    ("Enumerations enforced false and true", CAT(MOD(enumerations=(
        R("Enumeration", name="E", values=("a",), enforced=False),
        R("Enumeration", name="F", values=("a",), enforced=True))))),
    ("every other part well formed", CAT(
        entities=D(t=R("Entity", type_name="t", attributes=(ATTR(),), validity={"start": "a"}),
                   r=R("Relationship", type_name="r", roles=(R("Role", name="x", target="t", cardinality="one"),))),
        code_entities=D(), enumerations=D(E=R("Enumeration", name="E", values=("a",))), code_enumerations=D(),
        ext={"k": 1})),
]


# -- the answers ------------------------------------------------------------------------------------

def read_without_check(catalog) -> dict:
    """from_atoms (model.py:542-560) without its check_model (:561-564), line for line."""
    if not isinstance(catalog, a.SemanticCatalog):
        raise ProtoCorruptionError(f"A semantic catalog is a {a.SemanticCatalog.__type_name__}, not a "
                                   f"{type(catalog).__name__}")
    state = catalog._state()
    model = {"module_set": m._read_value(a.SemanticCatalog, "module_set", a.NAMES, state["module_set"], "module_set"),
             "modules": m._read_dictionary(state["modules"], (a.Module,), "modules"),
             "entities": m._read_dictionary(state["entities"], (a.Entity, a.Relationship), "entities")}
    if "code_entities" in state:
        model["code_entities"] = m._read_dictionary(state["code_entities"], (a.Entity, a.Relationship),
                                                    "code_entities")
    for top in ("enumerations", "code_enumerations"):
        if top in state:
            enumerations = m._read_dictionary(state[top], (a.Enumeration,), top)
            if enumerations:
                model[top] = enumerations
    if "ext" in state:
        ext = m._read_value(a.SemanticCatalog, "ext", a.EXT, state["ext"], "ext")
        if ext:
            model["ext"] = ext
    return model


def answer(tree) -> dict:
    catalog = build(tree)
    try:
        modules = read_without_check(catalog)["modules"]
    except ProtoCorruptionError as e:
        refused = {"error": "ProtoCorruptionError", "text": str(e)}
        try:
            m.from_atoms(catalog)
        except ProtoCorruptionError as f:
            if str(f) != str(e):
                raise SystemExit(f"py_rc6_catalog_items: from_atoms refuses with {f!s}, the mirror with {e!s}")
        else:
            raise SystemExit(f"py_rc6_catalog_items: from_atoms accepts what the mirror refuses: {e!s}")
        return {"refused": refused}
    return {"modules": {name: notation.describe(item) for name, item in modules.items()}}


def main(out: str) -> int:
    names = [name for name, _ in CASES]
    if len(set(names)) != len(names):
        raise SystemExit("py_rc6_catalog_items: two cases share a name")
    cases = [{"name": name, "catalog": tree, "answer": answer(tree)} for name, tree in CASES]
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"cases": cases}, f, indent=1)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    sys.exit(main(sys.argv[1]))
