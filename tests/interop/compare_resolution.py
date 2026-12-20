"""Compares proto_db's and protoBaseST's resolution of one space of the rc6 corpus (plan phase 2, Task 7;
tests/interop/rc6_corpus_resolution.sh).

Usage: python3 -I compare_resolution.py PY ST [--space NAME] [--modules TSV]

PY is py_rc6_resolution.py's answer, ST is _st_rc6_resolution.st's (both state the format); TSV is
rc6_corpus_modules.tsv (default: beside this script); NAME labels the messages. The two must be equal: the same
databases, module lists, registries, objects (by oid), linearizations, names and answers, with two named rules
and no other allowance:

- COMPUTED (Task 9d; decision P2-15): a descriptor hit (kind "descriptor") is compared like any answer: its
  position, kind, module, registry name and descriptor class, and the value of a Field or an end. A hit of a
  Computed or an Aggregate is compared on all of these but its value, which neither side records (evaluating
  an expression is phase 3): each answer must hold exactly the keys position, kind, descriptor, module and
  registry_name. Such a name is counted, as a computed name, not as a compared one.
- MISSING_MODULE: proto_db's refusal of a module this process cannot import matches protoBaseST's refusal of
  the same database and module, and only when 'm' is 'none' in the TSV. It applies wherever the refusal is the
  answer: the registry, a linearization, a name. proto_db's text must be exactly
  ProtoNotSupportedError "Database 'd' lists modules this process cannot load: Module 'm' cannot be imported
  from 'p': No module named 'p' (registry module 'm' has no Smalltalk version: rc6_corpus_modules.tsv)"
  (transactions.py:1261-1263, registry.py:740; the cause is py_rc6_resolution.py's import finder, Refuse),
  optionally followed by R202's suffix " (this failure is remembered for this module list in this process);
  ObjectSpace.reload_registry('d') retries it" (registry.py:964, transactions.py:1261), which protoBaseST never
  writes (deviation P2-17 (c)); any other ending is a difference. protoBaseST's text must be exactly
  ProtoNotSupportedError "Database 'd' lists modules this process cannot load: Module 'm' has no Smalltalk
  version in this image: no PBModule subclass declares it (load its file with Import from:)" (decision P2-3;
  docs/decisions.md lists this script among the places that hard-code it).

protoBaseST's 'directory' (the modules its side declares) must be exactly the TSV's 'smalltalk' modules.

Prints 'counts: N L M K D R S' and exits 0: N objects, L of them whose linearizations compare equal (the others are
refusals matched by MISSING_MODULE), M names whose answers compare equal (a Field's or an end's descriptor hit
included), K names whose answers are refusals matched by MISSING_MODULE, D computed names (a Computed's or an
Aggregate's hit, compared under COMPUTED without its value), R databases whose registry is refused under
MISSING_MODULE, S refusals matched by MISSING_MODULE (registry, linearization or name) whose proto_db text carries
R202's remembered suffix. Otherwise it prints the first difference, naming the space, the database, the oid and the
name, and exits 1.
"""
from __future__ import annotations

import ast
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
QUOTED = r"'(?:[^'\\]|\\.)*'"
PY_REFUSAL = re.compile(rf"^Database (?P<d>{QUOTED}) lists modules this process cannot load: "
                        rf"Module (?P<m>{QUOTED}) cannot be imported from (?P<p>{QUOTED}): ")
ST_TAIL = (" has no Smalltalk version in this image: no PBModule subclass declares it "
           "(load its file with Import from:)")


COMPUTED_KEYS = ["descriptor", "kind", "module", "position", "registry_name"]
EVALUATED = ("Computed", "Aggregate")


class Difference(Exception):
    pass


def computed(py, st) -> bool:
    """Whether the rule COMPUTED matches: both answers are the same hit of a Computed or an Aggregate, neither with
    a value."""
    if not (isinstance(py, dict) and isinstance(st, dict)):
        return False
    if py.get("kind") != "descriptor" or py.get("descriptor") not in EVALUATED:
        return False
    return sorted(py) == COMPUTED_KEYS and sorted(st) == COMPUTED_KEYS and py == st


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


def missing_module(db: str, py, st, modules: dict):
    """Whether the rule MISSING_MODULE matches proto_db's answer ``py`` with protoBaseST's ``st``: None when it
    does not, else whether proto_db's text carries R202's remembered suffix."""
    if not (isinstance(py, dict) and isinstance(st, dict)):
        return None
    if py.get("error") != "ProtoNotSupportedError" or st.get("error") != "ProtoNotSupportedError":
        return None
    text = py.get("text", "")
    found = PY_REFUSAL.match(text)
    if found is None:
        return None
    d, m, p = (ast.literal_eval(found.group(g)) for g in ("d", "m", "p"))
    if d != db or modules.get(m) != "none":
        return None
    exact = (f"Database {d!r} lists modules this process cannot load: Module {m!r} cannot be imported from {p!r}: "
             f"No module named {p!r} (registry module {m!r} has no Smalltalk version: rc6_corpus_modules.tsv)")
    remembered = (f"{exact} (this failure is remembered for this module list in this process); "
                  f"ObjectSpace.reload_registry({d!r}) retries it")
    if text not in (exact, remembered):
        return None
    if st.get("text") != f"Database {d!r} lists modules this process cannot load: Module {m!r}{ST_TAIL}":
        return None
    return text == remembered


def compare(py: dict, st: dict, modules: dict, space: str) -> tuple:
    smalltalk = sorted(name for name, kind in modules.items() if kind == "smalltalk")
    if sorted(st.get("directory", [])) != smalltalk:
        raise Difference(f"{space}: protoBaseST's directory declares {sorted(st.get('directory', []))}, "
                         f"the TSV's smalltalk modules are {smalltalk}")
    pdbs, sdbs = py["databases"], st["databases"]
    if sorted(pdbs) != sorted(sdbs):
        raise Difference(f"{space}: the databases are {sorted(pdbs)} in proto_db, {sorted(sdbs)} in protoBaseST")
    objects = linearizations = names = refusals = descriptors = refused = remembered = 0
    for db in sorted(pdbs):
        p, s = pdbs[db], sdbs[db]
        where = f"{space} database {db!r}"
        if p["list"] != s["list"]:
            raise Difference(f"{where}: the module list is {p['list']} in proto_db, {s['list']} in protoBaseST")
        if p["registry"] != s["registry"]:
            rule = missing_module(db, p["registry"], s["registry"], modules)
            if rule is None:
                raise Difference(f"{where}: the registry is {p['registry']} in proto_db, {s['registry']} in protoBaseST")
            refused += 1
            remembered += rule
        if sorted(p["objects"]) != sorted(s["objects"]):
            only_py = sorted(set(p["objects"]) - set(s["objects"]))
            only_st = sorted(set(s["objects"]) - set(p["objects"]))
            raise Difference(f"{where}: objects with persisted parents only in proto_db {only_py}, "
                             f"only in protoBaseST {only_st}")
        for oid in sorted(p["objects"]):
            po, so = p["objects"][oid], s["objects"][oid]
            objects += 1
            if po["linearization"] == so["linearization"]:
                linearizations += 1
            else:
                rule = missing_module(db, po["linearization"], so["linearization"], modules)
                if rule is None:
                    raise Difference(f"{where} oid {oid}: the linearization is {po['linearization']} in proto_db, "
                                     f"{so['linearization']} in protoBaseST")
                remembered += rule
            if sorted(po["names"]) != sorted(so["names"]):
                raise Difference(f"{where} oid {oid}: names only in proto_db "
                                 f"{sorted(set(po['names']) - set(so['names']))}, only in protoBaseST "
                                 f"{sorted(set(so['names']) - set(po['names']))}")
            for name in sorted(po["names"]):
                pa, sa = po["names"][name], so["names"][name]
                if isinstance(pa, dict) and pa.get("kind") == "descriptor" and pa.get("descriptor") in EVALUATED:
                    if not computed(pa, sa):        # rule COMPUTED: the value is phase 3's
                        raise Difference(f"{where} oid {oid} name {name!r}: proto_db answers {pa}, protoBaseST {sa}")
                    descriptors += 1
                    continue
                if pa == sa:
                    names += 1
                    continue
                rule = missing_module(db, pa, sa, modules)
                if rule is None:
                    raise Difference(f"{where} oid {oid} name {name!r}: proto_db answers {pa}, protoBaseST {sa}")
                refusals += 1
                remembered += rule
    return objects, linearizations, names, refusals, descriptors, refused, remembered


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
    print("counts: " + " ".join(str(n) for n in counts))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
