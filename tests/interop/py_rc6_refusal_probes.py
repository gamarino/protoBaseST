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


_REFERENCES = None


class _Loads(ast.NodeVisitor):
    """Every load of a name (x.name or a bare name) with its innermost enclosing function's qualified name."""

    def __init__(self, path, out):
        self.path, self.out, self.stack, self.functions = path, out, [], []

    def _scoped(self, node, function):
        self.stack.append(node.name)
        if function:
            self.functions.append(".".join(self.stack))
        self.generic_visit(node)
        if function:
            self.functions.pop()
        self.stack.pop()

    def visit_FunctionDef(self, node):
        self._scoped(node, True)

    visit_AsyncFunctionDef = visit_FunctionDef

    def visit_ClassDef(self, node):
        self._scoped(node, False)

    def _load(self, name, node):
        self.out.setdefault(name, []).append((self.path, self.functions[-1] if self.functions else "<module>",
                                              node))

    def generic_visit(self, node):
        for child in ast.iter_child_nodes(node):
            child._parent = node
        super().generic_visit(node)

    @staticmethod
    def _flows(node):
        """Whether the loaded value can be a function that runs later: called, or passed on (an argument, an
        assigned, returned, yielded or stored value, a lambda's body, a decorator). A load that is only read
        (an attribute or subscript base, a comparison, a test, a formatted field) runs nothing."""
        parent = getattr(node, "_parent", None)
        if isinstance(parent, ast.Call):
            return True                     # called (the func), or passed as an argument
        if isinstance(parent, ast.keyword):
            return True
        if isinstance(parent, (ast.Assign, ast.AnnAssign, ast.AugAssign, ast.NamedExpr, ast.Return, ast.Yield,
                               ast.YieldFrom, ast.Lambda, ast.Starred, ast.List, ast.Tuple, ast.Set, ast.Dict,
                               ast.IfExp, ast.BoolOp)):
            return not (isinstance(parent, ast.BoolOp) and isinstance(getattr(parent, "_parent", None),
                                                                     (ast.If, ast.While, ast.Assert)))
        if isinstance(parent, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
            return node in parent.decorator_list
        return False

    def visit_Attribute(self, node):
        if isinstance(node.ctx, ast.Load) and self._flows(node):
            self._load(node.attr, node)
        self.generic_visit(node)

    def visit_Name(self, node):
        if isinstance(node.ctx, ast.Load) and self._flows(node):
            self._load(node.id, node)


def references():
    """name -> [(path, qualified name of the innermost enclosing function, or '<module>')] of every load of the
    name in proto_db that can run it (_Loads._flows: a call, or a value passed on, x.name or a bare name). (A
    decorator or a default value is attributed to the function it decorates: conservative, it widens the loads.)"""
    global _REFERENCES
    if _REFERENCES is None:
        out = {}
        for path in proto_db_files():
            _Loads(path, out).visit(tree(path))
        _REFERENCES = out
    return _REFERENCES


#: The classes whose methods the cut holds by the instance rule: every reference to the class (its construction)
#: lies in a cut function, so an instance exists only inside a read (its methods' names are too common to close).
INSTANCE_CLASSES = {"_QueryReader", "StoredReader", "Members", "_Diagnosis"}
#: Python's protocol for code's `version.role` and `version[role]`: the user-facing reads of a version. The
#: engine reads a version's state through its record (Version._record), never through these.
USER_PROTOCOL = {("proto_db/semantic/entities.py", "Version.__getattr__"),
                 ("proto_db/semantic/entities.py", "Version.__getitem__")}


def _agent(path):
    return path.startswith("proto_db/agent/")


@probe
def agent_layer():
    """No module outside proto_db/agent imports the agent layer: an agent function runs only when an agent (or a
    user's code) calls it, never from the engine, so a by-name edge from the engine into it is no real call."""
    for path in proto_db_files():
        if _agent(path):
            continue
        package = path.split("/")[:-1]
        for node in ast.walk(tree(path)):
            names = []
            if isinstance(node, ast.Import):
                names = [a.name for a in node.names]
            elif isinstance(node, ast.ImportFrom):
                base = package[:len(package) - node.level + 1] if node.level else []
                module = ".".join(base + ([node.module] if node.module else []))
                names = [module] + [module + "." + a.name for a in node.names]
            for name in names:
                assert not (name == "proto_db.agent" or name.startswith("proto_db.agent.")), (path, node.lineno, name)


#: Loads of a selector's name that read a data field, not the function: (path, function, source, the field's
#: owner). The probe checks each source occurs there, and that the owner declares the field.
DATA_LOADS = [
    ("proto_db/semantic/entities.py", "Operations._indexed", "info.key.attribute", ("_Key", "attribute")),
    ("proto_db/semantic/entities.py", "Operations._key", "info.key.attribute", ("_Key", "attribute")),
]


def _class_of(path, qual):
    """The ClassDef that lexically holds the function qual, or None."""
    parts, node = qual.split("."), tree(path)
    found = None
    for part in parts[:-1]:
        nxt = next((n for n in node.body if isinstance(n, (ast.ClassDef, ast.FunctionDef, ast.AsyncFunctionDef))
                    and n.name == part), None)
        if nxt is None:
            return None
        node = nxt
        if isinstance(node, ast.ClassDef):
            found = node
    return found


def _fields(cls):
    """The data fields of a class: its __slots__, its NamedTuple fields, and every self.<name> it assigns."""
    out = set()
    for node in cls.body:
        if isinstance(node, ast.Assign) and any(isinstance(t, ast.Name) and t.id == "__slots__" for t in node.targets):
            out |= {c.value for c in ast.walk(node.value) if isinstance(c, ast.Constant) and isinstance(c.value, str)}
        if isinstance(node, ast.AnnAssign) and isinstance(node.target, ast.Name):
            out.add(node.target.id)
    for node in ast.walk(cls):
        targets = node.targets if isinstance(node, ast.Assign) else [node.target] \
            if isinstance(node, (ast.AnnAssign, ast.AugAssign)) else []
        for t in targets:
            if isinstance(t, ast.Attribute) and isinstance(t.value, ast.Name) and t.value.id == "self":
                out.add(t.attr)
    return out


def _methods(cls):
    return {n.name for n in cls.body if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef))}


def _locals(fn):
    """The parameters and assigned names of a function (a bare name of these is no module-level function)."""
    args = fn.args
    out = {a.arg for a in args.posonlyargs + args.args + args.kwonlyargs}
    out |= {a.arg for a in (args.vararg, args.kwarg) if a is not None}
    for node in ast.walk(fn):
        if isinstance(node, ast.Name) and isinstance(node.ctx, ast.Store):
            out.add(node.id)
    return out


def _class_node(name):
    for path in proto_db_files():
        for node in ast.walk(tree(path)):
            if isinstance(node, ast.ClassDef) and node.name == name:
                return node
    return None


def _reaching(cls, names):
    """names and every method of cls that reaches one of them through self.<method> (transitively)."""
    out, bodies = set(names), {n.name: n for n in cls.body if isinstance(n, (ast.FunctionDef, ast.AsyncFunctionDef))}
    while True:
        more = {name for name, fn in bodies.items() if name not in out and any(
            isinstance(n, ast.Attribute) and isinstance(n.value, ast.Name) and n.value.id == "self" and n.attr in out
            for n in ast.walk(fn))}
        if not more:
            return out
        out |= more


def _confined(path, where, cls_name, node, cut_methods):
    """Whether the construction node of cls_name inside the function where stays there unused for the cut's
    methods: assigned to one local, whose every use reads an attribute outside cut_methods (never passed on)."""
    fn = fn_node(path, where)
    parent = getattr(node, "_parent", None)         # the Name of the class; its parent is the Call
    assign = getattr(parent, "_parent", None)
    if not (isinstance(parent, ast.Call) and isinstance(assign, ast.Assign) and len(assign.targets) == 1
            and isinstance(assign.targets[0], ast.Name)):
        return False
    local = assign.targets[0].id
    for n in ast.walk(fn):
        if isinstance(n, ast.Name) and n.id == local and isinstance(n.ctx, ast.Load):
            use = getattr(n, "_parent", None)
            if not (isinstance(use, ast.Attribute) and use.value is n and use.attr not in cut_methods):
                return False
    return True


@probe
def read_selectors():
    """The cut of tests/interop/rc6_read_selectors.txt is closed. Every selector exists and is no write entry point
    (py_rc6_raise_sites.ENTRIES). For a method of an INSTANCE_CLASSES class, every construction of its class lies
    in a cut function, or stays in a local of its function whose uses read none of the cut's methods nor a method
    that reaches one through self (transitively). For any other
    selector, every load of its name that can run it (outside the agent layer, never imported by the engine: probe
    agent_layer) lies in a cut function or in USER_PROTOCOL; a method is loaded only as x.name, not self.name of a
    class holding name as a data field, nor a DATA_LOADS field; a module function also as a bare name that is no
    local. So a write reaches a selector only through the agent layer, a user's read of a version, or a public
    read no engine code calls."""
    here = os.path.dirname(os.path.abspath(__file__))
    sys.path.insert(0, here)
    from py_rc6_raise_sites import ENTRIES
    cut = set()
    for line in open(os.path.join(here, "rc6_read_selectors.txt"), encoding="utf-8"):
        name = line.split("#")[0].strip()
        if name:
            file_name, qual = name.rsplit(":", 1)
            assert qual in dict(functions(file_name)), name
            cut.add((file_name, qual))
    assert not cut & set(ENTRIES), sorted(cut & set(ENTRIES))
    for path, where, source, (owner, field) in DATA_LOADS:
        text = open(os.path.join(ROOT, path), encoding="utf-8").read()
        assert source in ast.get_source_segment(text, fn_node(path, where)), (path, where, source)
        assert field in _fields(_class_node(owner)), (owner, field)
    data = {(p, w, src) for p, w, src, _ in DATA_LOADS}
    held = cut | USER_PROTOCOL
    refs = references()
    open_refs = []
    for file_name, qual in sorted(cut):
        parts = qual.split(".")
        if len(parts) > 1 and parts[-2] in INSTANCE_CLASSES:
            cut_methods = _reaching(_class_node(parts[-2]),
                                    {q.split(".")[-1] for p, q in cut if q.split(".")[:-1] == parts[:-1]})
            for path, where, node in refs.get(parts[-2], []):
                if (path, where) in held or _agent(path) or isinstance(node, ast.Attribute):
                    continue
                if not _confined(path, where, parts[-2], node, cut_methods):
                    open_refs.append(f"{parts[-2]} built in {path}:{where}")
            continue
        method = len(parts) > 1
        for path, where, node in refs.get(parts[-1], []):
            if (path, where) in held or _agent(path):
                continue
            if isinstance(node, ast.Name):
                if method or (where != "<module>" and node.id in _locals(fn_node(path, where))):
                    continue
            else:
                text = open(os.path.join(ROOT, path), encoding="utf-8").read()
                if (path, where, ast.get_source_segment(text, node)) in data:
                    continue
                if isinstance(node.value, ast.Name) and node.value.id == "self" and where != "<module>":
                    cls = _class_of(path, where)
                    if cls is not None and not cls.bases and parts[-1] in _fields(cls) \
                            and parts[-1] not in _methods(cls):
                        continue
            open_refs.append(f"{parts[-1]} loaded in {path}:{where}")
    assert not open_refs, sorted(set(open_refs))


@probe
def view_qualifiers():
    """session.py:543 refuses qualifiers a caller gave SemanticSession._view, which only describe, statement_view
    and verbalization call, each with its own parameter 'qualifiers' (None by default, which returns before :543).
    describe and verbalization take it as a keyword only, and no call outside the agent layer passes a 'qualifiers'
    keyword (nor ** arguments) to a function of those names; the only calls of a statement_view with an argument
    outside the agent layer are statements.statement_view(item), the module's function. So only an agent or a
    user's read gives qualifiers."""
    session = "proto_db/semantic/session.py"
    loads = [(p, w) for p, w, _ in references().get("_view", [])]
    assert sorted(set(loads)) == sorted({(session, "SemanticSession." + n)
                                         for n in ("describe", "statement_view", "verbalization")}), loads
    for name in ("describe", "statement_view", "verbalization"):
        fn = fn_node(session, "SemanticSession." + name)
        calls = [n for n in ast.walk(fn) if isinstance(n, ast.Call) and getattr(n.func, "attr", None) == "_view"]
        assert calls and all(len(c.args) == 1 and isinstance(c.args[0], ast.Name) and c.args[0].id == "qualifiers"
                             and not c.keywords for c in calls), name
        if name != "statement_view":
            assert "qualifiers" in [a.arg for a in fn.args.kwonlyargs], name
    for path in proto_db_files():
        if _agent(path):
            continue
        for n in ast.walk(tree(path)):
            if not isinstance(n, ast.Call):
                continue
            called = n.func.attr if isinstance(n.func, ast.Attribute) else getattr(n.func, "id", None)
            if called in ("describe", "verbalization"):
                assert not any(k.arg in ("qualifiers", None) for k in n.keywords), (path, n.lineno)
            if called == "statement_view" and (n.args or n.keywords):
                assert isinstance(n.func, ast.Attribute) and isinstance(n.func.value, ast.Name) \
                    and n.func.value.id == "_statements", (path, n.lineno)


@probe
def migration_items():
    """migrations.py:319, statements.py:1510 and :1109: every migration statement in force has an op of BUILT_OPS
    and no qualifiers. Its item is built by SemanticSession._propose_migration (no 'qualifiers'), whose every caller
    passes the value of migrations.declared(), which calls _check_built(op) first; a proposal of the kind
    'migration' through propose is refused (its value is canonical, never a dict: statements.py:552); accept copies
    the proposal; replace keeps every field but the state (_state_change)."""
    from proto_db.values import canonical
    from proto_db.semantic.session import _state_change
    from proto_db.semantic.migrations import BUILT_OPS
    session, migrations = "proto_db/semantic/session.py", "proto_db/semantic/migrations.py"
    fn = fn_node(session, "SemanticSession._propose_migration")
    displays = [n for n in ast.walk(fn) if isinstance(n, ast.Dict)]
    assert displays and all("qualifiers" not in constants(d) for d in displays), "no qualifiers"
    assert not any(isinstance(t, ast.Subscript) and "qualifiers" in constants(t.slice)
                   for n in ast.walk(fn) if isinstance(n, ast.Assign) for t in n.targets), "no qualifiers set"
    callers = calls_of("_propose_migration", proto_db_files())
    assert sorted((p, q) for p, q, _ in callers) == [(migrations, "promote"), (session, "SemanticSession.declare_migration")]
    for path, qual, call in callers:
        caller = fn_node(path, qual)
        name = call.args[1].id
        values = [n.value for n in ast.walk(caller) if isinstance(n, ast.Assign)
                  and any(isinstance(t, ast.Name) and t.id == name for t in n.targets)]
        assert len(values) == 1 and isinstance(values[0], ast.Call) \
            and ast.unparse(values[0].func) in ("declared", "_migrations.declared"), (qual, ast.unparse(values[0]))
    body = fn_node(migrations, "declared").body
    assert any(isinstance(st, ast.Expr) and isinstance(st.value, ast.Call)
               and getattr(st.value.func, "id", None) == "_check_built" for st in body), "declared checks its op"
    assert type(canonical({"op": "rename"})) is not dict, "a proposed migration value is refused (:552)"
    old = {"kind": "migration", "value": {"op": "rename", "from": {}, "to": {"name": "b"}, "state": "declared"}}
    for changed in ({"op": "explode"}, {"to": {"name": "c"}}):
        try:
            _state_change(old, {**old["value"], **changed, "state": "backfilling"})
        except Exception:
            continue
        raise AssertionError(f"_state_change accepts {changed}")
    assert _state_change(old, {**old["value"], "state": "complete"})["op"] == "rename"
    assert "explode" not in BUILT_OPS


@probe
def same_atoms():
    """constraints.py:699 (_no_atom) is no refusal: exact_token calls it for an atom inside a value, and _same
    catches its error on the spot as 'changed' (:690-695). Checked by calling _same: a tuple of an atom is changed
    against an equal tuple of the same atom (tests/unit/constraints_same_atoms.st checks protoBaseST the same)."""
    import uuid
    from proto_db.semantic.constraints import _same

    class Atom:
        oid = uuid.uuid4()
    atom = Atom()
    assert _same((atom,), (atom,)) is False
    assert _same((1, 2), (1, 2)) is True
    first = (atom,)
    assert _same(first, first) is True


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
