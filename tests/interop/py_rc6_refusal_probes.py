"""The probes of the refusal map's 'unreachable' and 'read' rows (phase 5, Task 19, pre-review round), run by
tests/interop/rc6_refusal_map.sh over the git archive of the tag (rc6 read only).

Usage: python3 -P py_rc6_refusal_probes.py <rc6 source root>   (the rc6 interop venv's interpreter, PYTHONPATH_RC6)
Each probe checks, on the tag's own source (its syntax trees) or by calling its functions, the premise a row's reason
states; it prints 'ok <probe>' or 'FAIL <probe>: <why>'. The map's 'unreachable' rows and 'read' rows name a probe
(the evidence column a); tests/interop/py_rc6_refusal_map.py requires each named probe to print 'ok'. Exit 0 when
every probe holds, 1 otherwise.

  statement_items        statements.py:1096, :1102, :1133: check_statement has one caller,
                         SemanticSession._write_statement, and every caller of that builds its item as a dict whose
                         'status' is a constant of STATUSES; a 'retracted' or 'superseded' item's reason is the one
                         SemanticSession._reason checked first.
  built_ops              migrations.py:1385: BUILT_OPS is MIGRATION_OPS without 'reclassify', which _check_built
                         refuses before it reads BUILT_OPS.
  declared_state         migrations.py:1475: check_declarable is called by declared(), whose item states
                         'state': 'declared', and by check_statement under a test of that state, only.
  relax_required         migrations.py:1484: _change_of reads {'required': False} back from a relax only when the
                         item's 'from' is required, and check_declarable refuses a 'from' that is not the element
                         (:1408) before it calls _check_relax; _item keeps 'required'.
  conversion_item        migrations.py:1308: declared() writes a conversion as {'ast': ...}, or as _atom_conversion's
                         map for a relation_to_relationship, which _check_conversion never reads (it reads the
                         conversions of change_type, attribute_to_role and promote_note).
  semantic_changes       transactions.py:3551: semantic_changes() has one caller, Operations._check_operation, which
                         _atomic calls inside the session's guard (a semantic operation) only.
  read_selectors         every 'read' row: the readers _QueryReader and StoredReader are built in Operations.query
                         and query_stored alone, Operations._ordered and _grouped by Operations._query alone, which
                         Operations.query alone calls (so tests/interop/rc6_read_selectors.txt may cut them), and
                         each selector exists.
"""
import ast
import os
import sys

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
TREES = {}


def tree(path):
    if path not in TREES:
        with open(os.path.join(ROOT, path), encoding="utf-8") as handle:
            TREES[path] = ast.parse(handle.read(), path)
    return TREES[path]


def functions(path):
    """(qualified name, node) of every function of the module, methods as Class.method, nested ones as outer.inner."""
    out = []

    def walk(node, prefix):
        for child in ast.iter_child_nodes(node):
            if isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef)):
                out.append((prefix + child.name, child))
                walk(child, prefix + child.name + ".")
            elif isinstance(child, ast.ClassDef):
                walk(child, prefix + child.name + ".")
    walk(tree(path), "")
    return out


def calls_of(name, paths):
    """(path, enclosing function, call node) of every call whose callee is named name (f(...) or x.f(...))."""
    out = []
    for path in paths:
        for qual, fn in functions(path):
            for node in ast.walk(fn):
                if isinstance(node, ast.Call):
                    f = node.func
                    called = f.id if isinstance(f, ast.Name) else f.attr if isinstance(f, ast.Attribute) else None
                    if called == name and _innermost(fn, node, path) == qual:
                        out.append((path, qual, node))
    return out


def _innermost(fn, node, path):
    """The qualified name of the innermost function of path that holds node."""
    best, size = None, None
    for qual, f in functions(path):
        if f.lineno <= node.lineno <= f.end_lineno and (size is None or f.end_lineno - f.lineno < size):
            best, size = qual, f.end_lineno - f.lineno
    return best


def proto_db_files():
    out = []
    for base, _, files in os.walk(os.path.join(ROOT, "proto_db")):
        out += [os.path.relpath(os.path.join(base, f), ROOT) for f in files if f.endswith(".py")]
    return sorted(out)


def enclosing(path, node, kinds):
    """The innermost nodes of the given kinds of path's tree that hold node, innermost first."""
    found = [n for n in ast.walk(tree(path)) if isinstance(n, kinds) and n is not node
             and n.lineno <= node.lineno and node.end_lineno <= n.end_lineno]
    return sorted(found, key=lambda n: n.end_lineno - n.lineno)


def constants(node):
    return {n.value for n in ast.walk(node) if isinstance(n, ast.Constant)}


def fn_node(path, qual):
    return dict(functions(path))[qual]


PROBES = {}


def probe(fn):
    PROBES[fn.__name__] = fn
    return fn


@probe
def statement_items():
    from proto_db.semantic.statements import STATUSES
    calls = calls_of("check_statement", proto_db_files())
    where = sorted((p, q) for p, q, _ in calls)
    assert where == [("proto_db/semantic/session.py", "SemanticSession._write_statement")], where
    session = "proto_db/semantic/session.py"
    callers = calls_of("_write_statement", [session])
    assert len(callers) >= 8, callers
    for _, qual, call in callers:
        fn = fn_node(session, qual)
        assert isinstance(call.args[0], ast.Name) and call.args[0].id == "item", (qual, "the item")
        assigned = [n.value for n in ast.walk(fn) if isinstance(n, ast.Assign)
                    and any(isinstance(t, ast.Name) and t.id == "item" for t in n.targets)]
        assert assigned and all(isinstance(v, (ast.Dict, ast.DictComp)) for v in assigned), (qual, "a dict")
        statuses = []
        for node in ast.walk(fn):
            if isinstance(node, ast.Dict):
                for k, v in zip(node.keys, node.values):
                    if isinstance(k, ast.Constant) and k.value == "status":
                        assert isinstance(v, ast.Constant), (qual, "a constant status")
                        statuses.append(v.value)
        assert len(statuses) == 1 and statuses[0] in STATUSES, (qual, statuses)
        if statuses[0] in ("retracted", "superseded"):
            reasons = [n for n in ast.walk(fn) if isinstance(n, ast.Assign)
                       and any(isinstance(t, ast.Name) and t.id == "reason" for t in n.targets)
                       and isinstance(n.value, ast.Call) and getattr(n.value.func, "attr", None) == "_reason"]
            assert reasons and reasons[0].lineno < call.lineno, (qual, "the reason checked first")


@probe
def built_ops():
    from proto_db.semantic.migrations import BUILT_OPS, MIGRATION_OPS
    assert set(MIGRATION_OPS) - set(BUILT_OPS) == {"reclassify"}, (MIGRATION_OPS, BUILT_OPS)
    fn = fn_node("proto_db/semantic/migrations.py", "_check_built")
    tests = [n for n in fn.body if isinstance(n, ast.If)]
    assert "reclassify" in constants(tests[0].test) and "BUILT_OPS" in ast.unparse(tests[1].test), "the order"


@probe
def declared_state():
    calls = calls_of("check_declarable", proto_db_files())
    where = sorted((p, q) for p, q, _ in calls)
    assert where == [("proto_db/semantic/migrations.py", "declared"),
                     ("proto_db/semantic/statements.py", "check_statement")], where
    for path, qual, call in calls:
        if qual == "declared":
            fn = fn_node(path, qual)
            items = [n.value for n in ast.walk(fn) if isinstance(n, ast.Assign)
                     and any(isinstance(t, ast.Name) and t.id == "item" for t in n.targets)]
            assert len(items) == 1 and isinstance(items[0], ast.Dict), "one item display"
            pairs = {k.value: v for k, v in zip(items[0].keys, items[0].values) if isinstance(k, ast.Constant)}
            assert isinstance(pairs.get("state"), ast.Constant) and pairs["state"].value == "declared", pairs
        else:
            guards = [n for n in enclosing(path, call, ast.If) if "declared" in constants(n.test)
                      and "state" in constants(n.test)]
            assert guards, "check_statement calls it for a declared migration only"


@probe
def relax_required():
    from proto_db.semantic import migrations
    for before in ({"name": "x", "required": True}, {"name": "x"}, {"name": "x", "required": False}):
        for after in ({"name": "x"}, {"name": "x", "required": True}, {"name": "x", "cardinality": "many"},
                      {"name": "x", "enforced": False, "level": "warned"}):
            change = migrations._change_of("relax", {"from": before, "to": after})
            if change is not None and "required" in change:
                assert change == {"required": False} and before.get("required"), (before, after, change)
    assert migrations._item({"name": "x", "kind": "field", "value_type": "str", "required": True}).get("required")
    fn = fn_node("proto_db/semantic/migrations.py", "check_declarable")
    source = ast.get_source_segment(open(os.path.join(ROOT, "proto_db/semantic/migrations.py")).read(), fn)
    assert source.index('item.get("from") != before') < source.index("_check_relax("), "the order"


@probe
def conversion_item():
    path = "proto_db/semantic/migrations.py"
    writes = []
    for qual, fn in functions(path):
        for node in ast.walk(fn):
            if isinstance(node, ast.Assign):
                for t in node.targets:
                    if isinstance(t, ast.Subscript) and isinstance(t.slice, ast.Constant) \
                            and t.slice.value == "conversion":
                        writes.append((qual, node))
    assert writes and all(q == "declared" for q, _ in writes), [q for q, _ in writes]
    for _, node in writes:
        v = node.value
        if isinstance(v, ast.Call):
            assert getattr(v.func, "id", None) == "_atom_conversion", ast.unparse(v)
            guard = enclosing(path, node, ast.If)[0]
            assert "relation_to_relationship" in constants(guard.test), "the r2r branch"
        else:
            assert isinstance(v, ast.Dict) and [k.value for k in v.keys] == ["ast"], ast.unparse(v)
    calls = calls_of("_check_conversion", [path])
    assert [q for _, q, _ in calls] == ["check_declarable"], calls
    guard = enclosing(path, calls[0][2], ast.If)[0]
    assert constants(guard.test) >= {"change_type", "attribute_to_role", "promote_note"} \
        and "relation_to_relationship" not in constants(guard.test), ast.unparse(guard.test)


@probe
def semantic_changes():
    calls = calls_of("semantic_changes", proto_db_files())
    assert [(p, q) for p, q, _ in calls] == [("proto_db/semantic/entities.py", "Operations._check_operation")], calls
    calls = calls_of("_check_operation", proto_db_files())
    assert [(p, q) for p, q, _ in calls] == [("proto_db/semantic/entities.py", "_atomic.run")], calls
    path, _, call = calls[0]
    withs = [w for w in enclosing(path, call, ast.With)
             if any("_guard" in ast.unparse(item.context_expr) for item in w.items)]
    assert withs, "inside the session's guard"


@probe
def read_selectors():
    path = "proto_db/semantic/entities.py"
    built = {name: sorted(q for _, q, _ in calls_of(name, proto_db_files())) for name in ("_QueryReader", "StoredReader")}
    assert built == {"_QueryReader": ["Operations.query"], "StoredReader": ["query_stored"]}, built
    for name, by in (("_ordered", "Operations._query"), ("_grouped", "Operations._query"), ("_query", "Operations.query")):
        callers = sorted({q for _, q, _ in calls_of(name, [path])})
        assert callers == [by], (name, callers)
    here = os.path.dirname(os.path.abspath(__file__))
    for line in open(os.path.join(here, "rc6_read_selectors.txt"), encoding="utf-8"):
        name = line.split("#")[0].strip()
        if name:
            file_name, qual = name.rsplit(":", 1)
            assert qual in dict(functions(file_name)), name


def main():
    failed = 0
    for name, fn in PROBES.items():
        try:
            fn()
            print(f"ok {name}")
        except Exception as e:                  # an AssertionError, or the tag's source not as the probe reads it
            failed += 1
            print(f"FAIL {name}: {type(e).__name__}: {e}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
