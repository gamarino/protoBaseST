"""Compare ProtoBase's verifier dump with protoBaseST's (plan call C11).

Usage: python compare_dumps.py <py.json> <st.json> [--exact] [--allow RULE]...

The dumps are compared on the keys 'databases' and 'opaque_types' (atom counts depend on
the walk). demo.erp.AuditNote is deliberately unknown to protoST: an {"opaque": T} on the
protoST side equals {"object": T} on the Python side for that type only, and protoST lists
it in opaque_types where Python does not. Every other difference fails, and so does a pair
of dumps in which the AuditNote rule is never used (the opaque path must be exercised).
With --exact (a space that holds no Python-only type, such as one protoST wrote), no
normalisation is made: 'databases' and 'opaque_types' must be equal as they are.

--allow RULE names a deliberate difference (docs/deviations.md), the only one the comparison then
tolerates; a named rule that the pair of dumps never uses fails. One rule exists:

FORMAT3_ZONE_DATETIME (the rc6 read corpus, the legacy conformance space): protoBaseST does not
describe a root that holds a format-3 zone datetime (design 4.3: its UTC instant needs the zone's
rules), and _st_rc6_dump.st writes that root as {"refused": text}, text being PBNotation's
refusal, which names the wall clock and the zone ("The format-3 zone datetime 2026-11-01
01:30:00[America/New_York] ..."). Such a root equals Python's description of it when that
description holds a datetime ["instant", zone] whose UTC fields are the wall clock's instant in
that zone (Python's zoneinfo; either fold, as the text does not show it).
Exit 0 when equal, 1 otherwise (the first differing path is printed).
"""
import json
import re
import sys
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

PYTHON_ONLY = "demo.erp.AuditNote"
FORMAT3_ZONE_DATETIME = "FORMAT3_ZONE_DATETIME"
RULES = (FORMAT3_ZONE_DATETIME,)
_REFUSAL = re.compile(r"^The format-3 zone datetime (\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)(?:\.(\d{6}))?"
                      r"\[([^\]]+)\] ")


def _instants(value, zone, out):
    """Append the UTC fields of every datetime ["instant", zone] in Python's description ``value``."""
    pending = [value]
    while pending:
        v = pending.pop()
        if isinstance(v, dict):
            dt = v.get("datetime")
            if isinstance(dt, list) and len(dt) == 9 and dt[8] == ["instant", zone]:
                out.append(tuple(dt[:7]))
            pending.extend(v.values())
        elif isinstance(v, list):
            pending.extend(v)
    return out


def refusal_matches(text, py_description):
    """True when protoBaseST's refusal ``text`` names a wall clock whose instant Python's description holds."""
    m = _REFUSAL.match(text)
    if not m:
        return False
    y, mo, d, h, mi, sec = (int(g) for g in m.groups()[:6])
    us, zone = int(m.group(7) or 0), m.group(8)
    held = set(_instants(py_description, zone, []))
    for fold in (0, 1):
        utc = datetime(y, mo, d, h, mi, sec, us, tzinfo=ZoneInfo(zone), fold=fold).astimezone(timezone.utc)
        if (utc.year, utc.month, utc.day, utc.hour, utc.minute, utc.second, utc.microsecond) in held:
            return True
    return False


def apply_format3_zone_rule(py_databases, st_databases, counter):
    """protoBaseST's databases with each refused root replaced by Python's description of it, when the refusal
    matches it (refusal_matches); a refusal that does not match is left, so the comparison fails on it."""
    out = {}
    for name, st_db in st_databases.items():
        py_roots = dict((r[0], r[1]) for r in py_databases.get(name, {}).get("roots", []))
        roots = []
        for root, description in st_db.get("roots", []):
            if isinstance(description, dict) and list(description) == ["refused"] and root in py_roots \
                    and refusal_matches(description["refused"], py_roots[root]):
                counter[0] += 1
                description = py_roots[root]
            roots.append([root, description])
        out[name] = {**st_db, "roots": roots}
    return out


def normalise(value, counter):
    """protoST's dump with every opaque AuditNote described as Python describes it."""
    if isinstance(value, dict):
        if value.get("opaque") == PYTHON_ONLY:
            counter[0] += 1
            rest = {k: v for k, v in value.items() if k != "opaque"}
            return {"object": PYTHON_ONLY, **{k: normalise(v, counter) for k, v in rest.items()}}
        return {k: normalise(v, counter) for k, v in value.items()}
    if isinstance(value, list):
        return [normalise(v, counter) for v in value]
    return value


def first_difference(a, b, path="$"):
    if type(a) is not type(b):
        return f"{path}: {type(a).__name__} != {type(b).__name__}"
    if isinstance(a, dict):
        if list(a) != list(b) and sorted(a) != sorted(b):
            return f"{path}: keys {sorted(a)} != {sorted(b)}"
        for k in a:
            d = first_difference(a[k], b[k], f"{path}.{k}")
            if d:
                return d
        return None
    if isinstance(a, list):
        if len(a) != len(b):
            return f"{path}: length {len(a)} != {len(b)}"
        for i, (x, y) in enumerate(zip(a, b)):
            d = first_difference(x, y, f"{path}[{i}]")
            if d:
                return d
        return None
    return None if a == b else f"{path}: {a!r} != {b!r}"


def main(py_path: str, st_path: str, exact: bool = False, allow: tuple = ()) -> int:
    with open(py_path, encoding="utf-8") as f:
        py = json.load(f)
    with open(st_path, encoding="utf-8") as f:
        st = json.load(f)
    if exact:
        used = ""
        if FORMAT3_ZONE_DATETIME in allow:
            counter = [0]
            st = {**st, "databases": apply_format3_zone_rule(py["databases"], st["databases"], counter)}
            if counter[0] == 0:
                print(f"compare_dumps: --allow {FORMAT3_ZONE_DATETIME}, but no root was refused for it")
                return 1
            used = f", {counter[0]} roots by {FORMAT3_ZONE_DATETIME}"
        for label in ("opaque_types", "databases"):
            d = first_difference(py[label], st[label], label)
            if d:
                print(f"compare_dumps: differ at {d}")
                return 1
        print(f"compare_dumps: equal ({len(py['databases'])} databases, exact{used})")
        return 0
    if allow:
        print("compare_dumps: --allow is a rule of --exact")
        return 2
    counter = [0]
    st_databases = normalise(st["databases"], counter)
    if counter[0] == 0:
        print(f"compare_dumps: no opaque {PYTHON_ONLY} in protoST's dump: the opaque path was not exercised")
        return 1
    st_opaque = [t for t in st["opaque_types"] if t != PYTHON_ONLY]
    if PYTHON_ONLY not in st["opaque_types"]:
        print(f"compare_dumps: protoST's opaque_types lacks {PYTHON_ONLY}: {st['opaque_types']}")
        return 1
    for label, a, b in (("opaque_types", py["opaque_types"], st_opaque), ("databases", py["databases"], st_databases)):
        d = first_difference(a, b, label)
        if d:
            print(f"compare_dumps: differ at {d}")
            return 1
    print(f"compare_dumps: equal ({len(py['databases'])} databases, {counter[0]} opaque {PYTHON_ONLY} records)")
    return 0


if __name__ == "__main__":
    args, allow, rest = sys.argv[1:], [], []
    while args:
        a = args.pop(0)
        if a == "--allow" and args and args[0] in RULES:
            allow.append(args.pop(0))
        elif a == "--allow":
            print(f"compare_dumps: --allow needs one of {', '.join(RULES)}")
            sys.exit(2)
        elif a != "--exact":
            rest.append(a)
    if len(rest) != 2:
        print("usage: compare_dumps.py <py.json> <st.json> [--exact] [--allow RULE]...")
        sys.exit(2)
    sys.exit(main(rest[0], rest[1], exact="--exact" in sys.argv[1:], allow=tuple(allow)))
