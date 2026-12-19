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
describe a format-3 zone datetime (design 4.3: its UTC instant needs the zone's rules), so
_st_rc6_dump.st writes each one as the marker {"format3_zone": [year, month, day, hour, minute,
second, microsecond, fold, ["zone", key]]}, its stored wall clock, and describes everything around
it as usual. The rule converts each marker with CPython's zoneinfo (the stored fold) to the
description Python gives that value, {"datetime": [the UTC fields, fold 0, ["instant", key]]},
and then compares the dumps exactly. The markers must be in exactly the roots FORMAT3_ZONE_ROOTS
(database, root) and nowhere else.
Exit 0 when equal, 1 otherwise (the first differing path is printed).
"""
import json
import sys
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

PYTHON_ONLY = "demo.erp.AuditNote"
FORMAT3_ZONE_DATETIME = "FORMAT3_ZONE_DATETIME"
RULES = (FORMAT3_ZONE_DATETIME,)
#: The roots of the legacy conformance space that hold a format-3 zone datetime: the rule requires markers in
#: exactly these (the same three roots rc6_contents.st expects protoBaseST to refuse).
FORMAT3_ZONE_ROOTS = {("db", "invoice"), ("db", "maps"), ("db", "numbers")}


def _instant_of(marker):
    """Python's description of the format-3 zone datetime whose stored wall clock ``marker`` holds."""
    y, mo, d, h, mi, sec, us, fold, (form, zone) = marker
    if form != "zone":
        raise ValueError(f"not a format-3 zone datetime marker: {marker!r}")
    utc = datetime(y, mo, d, h, mi, sec, us, tzinfo=ZoneInfo(zone), fold=fold).astimezone(timezone.utc)
    return {"datetime": [utc.year, utc.month, utc.day, utc.hour, utc.minute, utc.second, utc.microsecond, 0,
                         ["instant", zone]]}


def _convert_markers(value, counter):
    """``value`` with every {"format3_zone": ...} marker replaced by _instant_of it; counts the markers."""
    if isinstance(value, dict):
        if list(value) == ["format3_zone"]:
            counter[0] += 1
            return _instant_of(value["format3_zone"])
        return {k: _convert_markers(v, counter) for k, v in value.items()}
    if isinstance(value, list):
        return [_convert_markers(v, counter) for v in value]
    return value


def apply_format3_zone_rule(st_databases, counter):
    """protoBaseST's databases with every marker converted (see the module docstring); ``None`` when a marker is
    outside FORMAT3_ZONE_ROOTS or one of those roots holds none."""
    out, marked = {}, set()
    for name, st_db in st_databases.items():
        converted = {}
        for section, entries in st_db.items():
            if section in ("roots", "mutables"):
                entries = [[entry[0], _marked(entry[1], (name, entry[0]) if section == "roots" else None,
                                             counter, marked)] for entry in entries]
            elif _convert_markers(entries, [0]) != entries:
                return None                                     # a marker in the indexes or the origin
            converted[section] = entries
        out[name] = converted
    return out if marked == FORMAT3_ZONE_ROOTS else None


def _marked(description, where, counter, marked):
    before = counter[0]
    converted = _convert_markers(description, counter)
    if counter[0] > before:
        marked.add(where)
    return converted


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
            databases = apply_format3_zone_rule(st["databases"], counter)
            if databases is None:
                print(f"compare_dumps: --allow {FORMAT3_ZONE_DATETIME}: the format-3 zone datetime markers are not in "
                      f"exactly the roots {sorted(FORMAT3_ZONE_ROOTS)}")
                return 1
            st = {**st, "databases": databases}
            used = f", {counter[0]} format-3 zone datetimes by {FORMAT3_ZONE_DATETIME}"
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
