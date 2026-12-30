"""The end indexes of two spaces, read by proto_db v2.0.0rc6 and compared (phase 5, Task 10 fix round 1).

Usage (the rc6 venv, PYTHONPATH the archive root and the directory of the scenario's registry modules):
    python py_rc6_end_indexes.py MINE THEIRS [--module NAME]...
MINE and THEIRS are space directories (FileStorage): the space protoBaseST wrote for a scenario and the space rc6
wrote for it. Each NAME is a registry module imported first (it declares the scenario's types). Prints one line
'ok: ...' or 'FAIL: ...' and exits 0 or 1.

Why: the dumps the scenario harness compares (st_semantic_to_py.sh check 1) show a collection's elements and never its
indexes, so a space whose ends lost their RangeIndex dumps the same. Here rc6 decodes each end collection of every
mutable of every committed version of every database, as the bytes hold it, and reports its class, its count, its index names, and for each index
its key spec, its total count and every stored occurrence in key order (iter_ordered), grouped by key: the groups in
the index's order, the occurrences of one key sorted (their order is a set's hash order). The two reports must be equal
with the cells' ids mapped: a cell is named by its type and its 'name' or 'label' (unique in the scenario), never by
its uuid; a record held in an end (a relationship atom, an entry {member, key}) is written with its attributes.
"""
import json
import sys

from proto_db import ObjectSpace
from proto_db.storage.file import FileStorage
from proto_db.indexing.keyed import member_key
from proto_db.values import MutableObject, order_key


def cell_label(tr, name: str) -> str:
    record = tr.get_mutable(name)
    own = getattr(record, "_own", {}) or {}
    for attr in ("name", "label"):
        if attr in own and isinstance(own[attr], str):
            return f"{name.split('#')[0]}:{own[attr]}"
    return f"{name.split('#')[0]}:?"


def form(tr, value):
    if isinstance(value, MutableObject):
        return {"cell": cell_label(tr, value.name)}
    own = getattr(value, "_own", None)
    if own is not None:
        return {"record": type(value).__dict__.get("__type_name__") or type(value).__name__,
                "attrs": {key: form(tr, v) for key, v in sorted(own.items())}}
    if value is None or isinstance(value, (bool, int, str, float)):
        return value
    return {"repr": repr(value)}


def in_group_ascending(index, elements: list) -> bool:
    """Whether, inside each key group, ``index``'s stored occurrences come ascending by rc6's member key
    (indexing/keyed.py member_key under values.order_key; ledger line 137): the order the groups() report does not
    compare, since a member key holds an atom's oid, checked on each side instead."""
    path = getattr(index.key_spec, "arg", None)
    previous = None
    for element in elements:
        own = getattr(element, "_own", None) or {}
        key = order_key(own.get(path)) if path in own else None
        mine = order_key(member_key(element))
        if previous is not None and previous[0] == key and mine < previous[1]:
            return False
        previous = (key, mine)
    return True


def groups(index, ordered: list) -> list:
    """The occurrences of ``index`` in key order as [key, its occurrences sorted] groups: the order of the key groups
    is the index's, the order inside one group is the hash order of a set (a member's uuid cell name decides it on
    each side), never compared."""
    path = getattr(index.key_spec, "arg", None)
    out = []
    for occurrence in ordered:
        attrs = occurrence.get("attrs", {}) if isinstance(occurrence, dict) else {}
        key = attrs.get(path, {"absent": True})
        if out and out[-1][0] == key:
            out[-1][1].append(occurrence)
        else:
            out.append([key, [occurrence]])
    return [[key, sorted(members, key=lambda m: json.dumps(m, sort_keys=True))] for key, members in out]


def ends(tr, names, database: str, version: int) -> list:
    """The end collections of the cells ``names`` read through ``tr`` (a transaction or a snapshot), as report rows."""
    out = []
    for name in names:
        own = getattr(tr.get_mutable(name), "_own", None) or {}
        for attr, value in sorted(own.items()):
            if not hasattr(value, "index_names"):
                continue
            indexes = []
            for index_name in value.index_names():
                index = value.get_index(index_name)
                elements = list(index.iter_ordered())
                indexes.append({"name": index_name, "key_spec": repr(index.key_spec),
                                "class": type(index).__name__, "total_count": index.total_count,
                                "in_group_ascending": in_group_ascending(index, elements),
                                "groups": groups(index, [form(tr, e) for e in elements])})
            out.append({"database": database, "version": version, "owner": cell_label(tr, name), "end": attr,
                        "class": type(value).__name__, "count": value.count, "indexes": indexes})
    return out


def report(path: str) -> list:
    """Every end collection of every committed version of every database (ledger line 137: the head alone missed an
    index an earlier commit wrote wrong and a later one rewrote), each row numbered by its version counted from the
    oldest (1), so two spaces whose histories differ in length differ here."""
    space = ObjectSpace(FileStorage(path))
    out = []
    try:
        for database in sorted(space.list_databases()):
            db = space.open_database(database)
            entries = list(reversed(db.history()))
            for number, entry in enumerate(entries, start=1):
                snapshot = db.snapshot_at(entry)
                out.extend(ends(snapshot, snapshot.mutable_names, database, number))
    finally:
        space.close()
    return sorted(out, key=lambda r: json.dumps(r, sort_keys=True))


def main(argv: list) -> int:
    args = list(argv)
    modules = []
    while "--module" in args:
        i = args.index("--module")
        modules.append(args[i + 1])
        del args[i:i + 2]
    if len(args) != 2:
        print("usage: py_rc6_end_indexes.py MINE THEIRS [--module NAME]...", file=sys.stderr)
        return 2
    for module in modules:
        __import__(module)
    mine, theirs = report(args[0]), report(args[1])
    indexed = sum(1 for r in theirs if r["indexes"])
    versions = len({(r["database"], r["version"]) for r in theirs})
    if mine != theirs:
        print("FAIL: the end indexes differ (mine, then rc6's):")
        print(json.dumps(mine, sort_keys=True, indent=1))
        print(json.dumps(theirs, sort_keys=True, indent=1))
        return 1
    disordered = [r for r in mine + theirs for i in r["indexes"] if not i["in_group_ascending"]]
    if disordered:
        print("FAIL: an index holds a key group out of rc6's member-key order: " + json.dumps(disordered[0]))
        return 1
    if not indexed:
        print("FAIL: rc6's space holds no indexed end: nothing was compared")
        return 1
    print(f"ok: the end indexes of {len(theirs)} end collections over {versions} committed versions ({indexed} "
          f"indexed, {sum(len(r['indexes']) for r in theirs)} indexes) equal rc6's, every occurrence by key in key "
          f"order")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
