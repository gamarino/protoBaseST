"""The raise statements of proto_db v2.0.0rc6's semantic write paths (phase 5, Task 19, Step 1): the rows of
tests/interop/rc6_refusal_map.tsv, which rc6_refusal_map.sh re-derives with this script from a git archive of the
tag and compares.

Usage: python3 py_rc6_raise_sites.py <rc6 source root> [--why <path:line> | --cut <selectors file>]
Prints one tab-separated line per `raise` statement of the audited files that the call graph reaches from an S5-W
entry point: path:line, the enclosing function, the exception (as written), the message's literal text with each
formatted field written {}. With --cut, the graph never enters the functions the file lists (one
'<path>:<qualified name>' per line, '#' comments; tests/interop/rc6_read_selectors.txt): a site it no longer
reaches is reached only through them (the refusal map's 'read' rows, Task 19's pre-review round).

The call graph is static and over-approximating: a call or reference `self.f`/`cls.f` inside a class resolves to
the methods named f of that class, its bases and its subclasses (by name), a bare name to the module's own function
or class of that name or the one it imports, `module.f` to the imported module's f, and any other `x.f` to every
function or method named f anywhere in proto_db; a reference that is not a call (a callback passed on) is an edge
too, and a function nested in another is reached with it.
"""
import ast
import collections
import os
import sys

AUDITED = ["proto_db/semantic/session.py", "proto_db/semantic/entities.py", "proto_db/semantic/constraints.py",
           "proto_db/semantic/rules.py", "proto_db/semantic/statements.py", "proto_db/semantic/migrations.py",
           "proto_db/semantic/notes.py", "proto_db/semantic/classes.py", "proto_db/transactions.py",
           "proto_db/registry.py", "proto_db/catalog/atoms.py"]

SESSION_WRITES = ["declare_migration", "extend", "declare_type", "note", "audit", "create", "update", "reclassify",
                  "link", "unlink", "relate", "unrelate", "supersede", "invoke", "propose", "accept", "promote",
                  "replace", "retract", "withdraw"]
ENTRIES = [("proto_db/semantic/session.py", "SemanticSession." + n) for n in SESSION_WRITES] + [
    ("proto_db/semantic/migrations.py", "backfill"),                    # Database backfill
    ("proto_db/transactions.py", "Transaction.install_module"),
    ("proto_db/transactions.py", "Transaction.set_catalog_object"),
    ("proto_db/transactions.py", "Database.new_transaction"),           # attribution=
    ("proto_db/transactions.py", "ObjectSpace.__init__"),               # accept_policy=
    ("proto_db/transactions.py", "Transaction._check_semantic_commit"),  # the commit of a semantic write
]


def module_of(path):
    return path[:-3].replace("/", ".").removesuffix(".__init__")


class Index:
    def __init__(self, root):
        self.root = root
        self.defs = {}                                  # (path, qualname) -> node
        self.by_name = collections.defaultdict(set)     # bare name -> keys
        self.module_defs = collections.defaultdict(dict)  # path -> top-level name -> key (function or class)
        self.class_methods = collections.defaultdict(dict)  # (path, class qualname) -> method name -> key
        self.class_bases = {}                           # (path, class qualname) -> base names
        self.classes_by_name = collections.defaultdict(set)
        self.imports = collections.defaultdict(dict)    # path -> local name -> ("module", modname) | ("name", mod, n)
        self.paths = {}
        self.module_tables = collections.defaultdict(lambda: collections.defaultdict(set))  # path -> global -> names
        for dirpath, _, files in os.walk(os.path.join(root, "proto_db")):
            for f in sorted(files):
                if f.endswith(".py"):
                    path = os.path.relpath(os.path.join(dirpath, f), root)
                    self.paths[module_of(path)] = path
        for path in sorted(self.paths.values()):
            self._collect(path, ast.parse(open(os.path.join(root, path), encoding="utf-8").read()))

    def _collect(self, path, tree):
        mod = module_of(path)

        def resolve_from(node):
            if node.level == 0:
                return node.module or ""
            base = mod.split(".")
            if not path.endswith("__init__.py"):
                base = base[:-1]
            base = base[:len(base) - (node.level - 1)] if node.level > 1 else base
            return ".".join(base + ([node.module] if node.module else []))

        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for a in node.names:
                    self.imports[path][a.asname or a.name.split(".")[0]] = ("module", a.name)
            elif isinstance(node, ast.ImportFrom):
                src = resolve_from(node)
                for a in node.names:
                    local = a.asname or a.name
                    if f"{src}.{a.name}" in self.paths:
                        self.imports[path][local] = ("module", f"{src}.{a.name}")
                    else:
                        self.imports[path][local] = ("name", src, a.name)

        for stmt in tree.body:                   # module-level tables of callables (_VALUE_CHECKS[kind] = f)
            targets = []
            if isinstance(stmt, (ast.Assign, ast.AnnAssign, ast.AugAssign)):
                for t in (stmt.targets if isinstance(stmt, ast.Assign) else [stmt.target]):
                    while isinstance(t, (ast.Subscript, ast.Attribute)):
                        t = t.value
                    if isinstance(t, ast.Name):
                        targets.append(t.id)
            for name in targets:
                for n in ast.walk(stmt.value if stmt.value is not None else stmt):
                    if isinstance(n, ast.Name):
                        self.module_tables[path][name].add(n.id)

        def visit(node, stack, cls):
            for child in ast.iter_child_nodes(node):
                if isinstance(child, ast.ClassDef):
                    q = ".".join(stack + [child.name])
                    self.class_bases[(path, q)] = [b.id if isinstance(b, ast.Name) else
                                                   b.attr if isinstance(b, ast.Attribute) else "" for b in child.bases]
                    self.classes_by_name[child.name].add((path, q))
                    if not stack:
                        self.module_defs[path][child.name] = (path, q)
                    visit(child, stack + [child.name], (path, q))
                elif isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef)):
                    q = ".".join(stack + [child.name])
                    key = (path, q)
                    self.defs[key] = child
                    self.by_name[child.name].add(key)
                    if not stack:
                        self.module_defs[path][child.name] = key
                    if cls is not None and stack and stack[-1] == cls[1].split(".")[-1]:
                        self.class_methods[cls][child.name] = key
                    visit(child, stack + [child.name], None)
                else:
                    visit(child, stack, cls)

        visit(tree, [], None)

    def related_classes(self, cls):
        """cls, its bases and its subclasses, transitively, by class name."""
        out, todo = {cls}, [cls]
        while todo:
            c = todo.pop()
            for b in self.class_bases.get(c, ()):
                for k in self.classes_by_name.get(b, ()):
                    if k not in out:
                        out.add(k)
                        todo.append(k)
            name = c[1].split(".")[-1]
            for k, bases in self.class_bases.items():
                if name in bases and k not in out:
                    out.add(k)
                    todo.append(k)
        return out

    def constructors(self, cls):
        out = set()
        for c in self.related_classes(cls):
            for m in ("__init__", "__new__", "__post_init__", "__init_subclass__"):
                if m in self.class_methods.get(c, {}):
                    out.add(self.class_methods[c][m])
        return out

    def resolve_name(self, path, name):
        """A bare name in the module at path."""
        out = set()
        key = self.module_defs[path].get(name)
        if key is None and name in self.imports[path]:
            imp = self.imports[path][name]
            if imp[0] == "name" and imp[1] in self.paths:
                key = self.module_defs[self.paths[imp[1]]].get(imp[2])
                if key is None:                     # re-exported: follow one more import
                    target = self.paths[imp[1]]
                    imp2 = self.imports[target].get(imp[2])
                    if imp2 and imp2[0] == "name" and imp2[1] in self.paths:
                        key = self.module_defs[self.paths[imp2[1]]].get(imp2[2])
        if key is None:
            return out
        if key in self.defs:
            out.add(key)
        else:                                      # a class: its constructors, and __call__ of instances is by attr
            out |= self.constructors(key)
        return out

    def edges(self, key):
        path, q = key
        node = self.defs[key]
        parts = q.split(".")
        cls = None
        for i in range(len(parts) - 1, 0, -1):
            if (path, ".".join(parts[:i])) in self.class_bases:
                cls = (path, ".".join(parts[:i]))
                break
        out = set()
        for n in ast.walk(node):
            if isinstance(n, ast.Name) and isinstance(n.ctx, ast.Load):
                out |= self.resolve_name(path, n.id)
                for used in self.module_tables[path].get(n.id, ()):
                    out |= self.resolve_name(path, used)
            elif isinstance(n, ast.Attribute):
                v = n.value
                if isinstance(v, ast.Name) and v.id in ("self", "cls") and cls is not None:
                    found = set()
                    for c in self.related_classes(cls):
                        k = self.class_methods.get(c, {}).get(n.attr)
                        if k:
                            found.add(k)
                    out |= found if found else self.by_name.get(n.attr, set())
                elif isinstance(v, ast.Name) and self.imports[path].get(v.id, ("",))[0] == "module":
                    target = self.paths.get(self.imports[path][v.id][1])
                    if target is not None:
                        k = self.module_defs[target].get(n.attr)
                        if k in self.defs:
                            out.add(k)
                        elif k is not None:
                            out |= self.constructors(k)
                elif isinstance(v, ast.Call) and isinstance(v.func, ast.Name) and v.func.id == "super" and cls:
                    for c in self.related_classes(cls):
                        k = self.class_methods.get(c, {}).get(n.attr)
                        if k:
                            out.add(k)
                else:
                    out |= self.by_name.get(n.attr, set())
                    for k in self.classes_by_name.get(n.attr, ()):  # module.Class(...) through an alias
                        out |= self.constructors(k)
        return out

    def reached(self, entries, cut=frozenset()):
        seen, todo = set(entries), list(entries)
        while todo:
            for e in self.edges(todo.pop()):
                if e not in seen and e not in cut:
                    seen.add(e)
                    todo.append(e)
        return seen

    def why(self, entries, target):
        """A shortest call path from an entry to target."""
        prev, todo = {e: None for e in entries}, collections.deque(entries)
        while todo:
            k = todo.popleft()
            if k == target:
                path = []
                while k is not None:
                    path.append(k)
                    k = prev[k]
                return list(reversed(path))
            for e in sorted(self.edges(k)):
                if e not in prev:
                    prev[e] = k
                    todo.append(e)
        return None


def literal(node):
    """The literal text of a message expression, formatted fields as {}."""
    if isinstance(node, ast.Constant) and isinstance(node.value, str):
        return node.value
    if isinstance(node, ast.JoinedStr):
        return "".join(v.value if isinstance(v, ast.Constant) else "{}" for v in node.values)
    if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
        return literal(node.left) + literal(node.right)
    if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Mod):
        return literal(node.left)
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and node.func.attr == "format":
        return literal(node.func.value)
    return "{}"


def raises(root, path):
    """(line, enclosing top-level def key or None, nested qualname, exception, message) per raise in path."""
    tree = ast.parse(open(os.path.join(root, path), encoding="utf-8").read())
    out = []

    def visit(node, stack, top):
        for child in ast.iter_child_nodes(node):
            if isinstance(child, ast.ClassDef):
                visit(child, stack + [child.name], top)
            elif isinstance(child, (ast.FunctionDef, ast.AsyncFunctionDef)):
                q = ".".join(stack + [child.name])
                visit(child, stack + [child.name], top or (path, q))
            else:
                if isinstance(child, ast.Raise):
                    exc, msg = "(re-raise)", ""
                    if child.exc is not None:
                        e = child.exc
                        if isinstance(e, ast.Call):
                            exc = ast.unparse(e.func)
                            msg = literal(e.args[0]) if e.args else ""
                        else:
                            exc = ast.unparse(e)
                    out.append((child.lineno, top, ".".join(stack), exc, msg.replace("\t", " ").replace("\n", " ")))
                visit(child, stack, top)

    visit(tree, [], None)
    return out


def main():
    root = sys.argv[1]
    index = Index(root)
    for e in ENTRIES:
        if e not in index.defs:
            raise SystemExit(f"no entry point {e}")
    if len(sys.argv) == 4 and sys.argv[2] == "--why":
        path, line = sys.argv[3].rsplit(":", 1)
        for ln, top, q, exc, msg in raises(root, path):
            if ln == int(line):
                chain = index.why(ENTRIES, top)
                print(" -> ".join(f"{p}:{n}" for p, n in chain) if chain else "unreached")
        return
    cut = frozenset()
    if len(sys.argv) == 4 and sys.argv[2] == "--cut":
        names = [line.split("#")[0].strip() for line in open(sys.argv[3], encoding="utf-8")]
        cut = frozenset(tuple(name.rsplit(":", 1)) for name in names if name)
        missing = sorted(f"{p}:{q}" for p, q in cut if (p, q) not in index.defs)
        if missing:
            raise SystemExit(f"no such function to cut: {missing}")
    seen = index.reached(ENTRIES, cut)
    for path in AUDITED:
        for ln, top, q, exc, msg in raises(root, path):
            if top is not None and top in seen:
                print(f"{path}:{ln}\t{q}\t{exc}\t{msg}")


if __name__ == "__main__":
    main()
