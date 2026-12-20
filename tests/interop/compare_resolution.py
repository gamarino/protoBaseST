"""Compares proto_db's and protoBaseST's resolution of one space of the rc6 corpus (plan phase 2, Task 7;
tests/interop/rc6_corpus_resolution.sh).

Usage: python3 -I compare_resolution.py PY ST [--space NAME] [--modules TSV]

PY is py_rc6_resolution.py's answer, ST is _st_rc6_resolution.st's (both state the format); TSV is
rc6_corpus_modules.tsv (default: beside this script); NAME labels the messages. The two must be equal: the same
databases, module lists, registries, objects (by oid), linearizations, names and answers, with two named rules
and no other allowance:

- DESCRIPTOR: a name proto_db answers with a semantic descriptor hit (kind "descriptor") is not compared, only
  counted: phase 3 compares descriptors (Task 9d narrows this rule). protoBaseST must still answer the name.
- MISSING_MODULE: proto_db's refusal of a module this process cannot import,
  ProtoNotSupportedError "Database 'd' lists modules this process cannot load: Module 'm' cannot be imported
  from ...", matches protoBaseST's refusal of the same database and module, ProtoNotSupportedError
  "Database 'd' lists modules this process cannot load: Module 'm' has no Smalltalk version in this image: no
  PBModule subclass declares it (load its file with Import from:)" (decision P2-3), and only when 'm' is
  'none' in the TSV. It applies wherever the refusal is the answer: the registry, a linearization, a name.

protoBaseST's 'directory' (the modules its side declares) must be exactly the TSV's 'smalltalk' modules.

Prints 'counts: N M D R' (N objects, M names compared or counted, D descriptor names, R databases refused by
the rule MISSING_MODULE) and exits 0, or prints the first difference, naming the space, the database, the oid
and the name, and exits 1.
"""
from __future__ import annotations

import ast
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PY_REFUSAL = re.compile(r"^Database (?P<d>'(?:[^'\\]|\\.)*') lists modules this process cannot load: "
                        r"Module (?P<m>'(?:[^'\\]|\\.)*') cannot be imported from ")
ST_TAIL = (" has no Smalltalk version in this image: no PBModule subclass declares it "
           "(load its file with Import from:)")


class Difference(Exception):
    pass


def read_modules(path: str) -> dict:
    modules = {}
    with open(path, encoding="utf-8") as f:
        for line in f:
            if not line.strip() or line.startswith("#"):
                continue
            name, _, status = line.rstrip("\n").partition("\t")
            kind, _, detail = status.partition(" ")
            if kind not in ("smalltalk", "none") or not detail or name in modules:
                raise SystemExit(f"compare_resolution: {path}: a malformed line {line!r}")
            modules[name] = kind
    return modules


def missing_module(db: str, py, st, modules: dict) -> bool:
    """Whether the rule MISSING_MODULE matches proto_db's answer ``py`` with protoBaseST's ``st``."""
    if not (isinstance(py, dict) and isinstance(st, dict)):
        return False
    if py.get("error") != "ProtoNotSupportedError" or st.get("error") != "ProtoNotSupportedError":
        return False
    found = PY_REFUSAL.match(py.get("text", ""))
    if found is None:
        return False
    d, m = ast.literal_eval(found.group("d")), ast.literal_eval(found.group("m"))
    if d != db or modules.get(m) != "none":
        return False
    return st.get("text") == f"Database {d!r} lists modules this process cannot load: Module {m!r}{ST_TAIL}"


def compare(py: dict, st: dict, modules: dict, space: str) -> tuple:
    smalltalk = sorted(name for name, kind in modules.items() if kind == "smalltalk")
    if sorted(st.get("directory", [])) != smalltalk:
        raise Difference(f"{space}: protoBaseST's directory declares {sorted(st.get('directory', []))}, "
                         f"the TSV's smalltalk modules are {smalltalk}")
    pdbs, sdbs = py["databases"], st["databases"]
    if sorted(pdbs) != sorted(sdbs):
        raise Difference(f"{space}: the databases are {sorted(pdbs)} in proto_db, {sorted(sdbs)} in protoBaseST")
    objects = names = descriptors = refused = 0
    for db in sorted(pdbs):
        p, s = pdbs[db], sdbs[db]
        where = f"{space} database {db!r}"
        if p["list"] != s["list"]:
            raise Difference(f"{where}: the module list is {p['list']} in proto_db, {s['list']} in protoBaseST")
        if p["registry"] != s["registry"]:
            if not missing_module(db, p["registry"], s["registry"], modules):
                raise Difference(f"{where}: the registry is {p['registry']} in proto_db, {s['registry']} in protoBaseST")
            refused += 1
        if sorted(p["objects"]) != sorted(s["objects"]):
            only_py = sorted(set(p["objects"]) - set(s["objects"]))
            only_st = sorted(set(s["objects"]) - set(p["objects"]))
            raise Difference(f"{where}: objects with persisted parents only in proto_db {only_py}, "
                             f"only in protoBaseST {only_st}")
        for oid in sorted(p["objects"]):
            po, so = p["objects"][oid], s["objects"][oid]
            objects += 1
            if po["linearization"] != so["linearization"] and not missing_module(
                    db, po["linearization"], so["linearization"], modules):
                raise Difference(f"{where} oid {oid}: the linearization is {po['linearization']} in proto_db, "
                                 f"{so['linearization']} in protoBaseST")
            if sorted(po["names"]) != sorted(so["names"]):
                raise Difference(f"{where} oid {oid}: names only in proto_db "
                                 f"{sorted(set(po['names']) - set(so['names']))}, only in protoBaseST "
                                 f"{sorted(set(so['names']) - set(po['names']))}")
            for name in sorted(po["names"]):
                pa, sa = po["names"][name], so["names"][name]
                names += 1
                if pa.get("kind") == "descriptor":
                    descriptors += 1                # rule DESCRIPTOR: phase 3 compares it
                    continue
                if pa != sa and not missing_module(db, pa, sa, modules):
                    raise Difference(f"{where} oid {oid} name {name!r}: proto_db answers {pa}, protoBaseST {sa}")
    return objects, names, descriptors, refused


def main(argv: list) -> int:
    args, space, tsv = [], "?", os.path.join(HERE, "rc6_corpus_modules.tsv")
    i = 0
    while i < len(argv):
        if argv[i] in ("--space", "--modules") and i + 1 < len(argv):
            if argv[i] == "--space":
                space = argv[i + 1]
            else:
                tsv = argv[i + 1]
            i += 2
            continue
        args.append(argv[i])
        i += 1
    if len(args) != 2:
        print(__doc__.split("\n\n")[1])
        return 2
    with open(args[0], encoding="utf-8") as f:
        py = json.load(f)
    with open(args[1], encoding="utf-8") as f:
        st = json.load(f)
    try:
        counts = compare(py, st, read_modules(tsv), space)
    except Difference as e:
        print(f"DIFFERENCE: {e}")
        return 1
    print("counts: %d %d %d %d" % counts)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
