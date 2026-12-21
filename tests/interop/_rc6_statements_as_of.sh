#!/usr/bin/env bash
# The rc6 half of tests/unit/semantic_as_of.st's statement case (plan phase 3, Task 9; Review Focus 3, "reading with
# the wrong version's statements"); never run as a test on its own (the runner skips files starting with '_').
#
#   _rc6_statements_as_of.sh record OUT    records the rc6 corpus into OUT/corpus (rc6_semantic_corpus.sh), then
#                                          writes the statement case's requests and rc6's answers into OUT
#   _rc6_statements_as_of.sh compare OUT   compares OUT/actual*.jsonl, which semantic_as_of.st writes through
#                                          PBSemanticJson, with rc6's, through compare_semantic.py --strict (the
#                                          describes grouped by which of notes and conflicts rc6's answer holds,
#                                          since describe writes each only when there is one; protoBaseST's
#                                          answer must hold the same keys)
#
# record selects, among the corpus's describe records (answers, not held out, no pending writes), every database and
# type that was described at two or more refs with different notes or conflicts: the statements root of that
# database changed between those versions. Every describe record of those types is a request
# (OUT/requests.jsonl: {space, database, ref, type_name}, space an absolute directory) and its record the expected
# outcome (OUT/expected.jsonl, labels in OUT/labels.txt), compared on the keys notes and conflicts only (the other
# keys of the session's describe are Task 11's). It also reads, with rc6, the database examples/model/build_erp.py
# builds (the corpus space model/erp/space, database erp) at its versions 5, 8 and 9: OUT/erp_requests.jsonl
# ({space, database, ref, version}) and OUT/erp_expected.jsonl, one outcome per version whose answer is
# {"items": statement_items of the version's statements root, "total_definitions": the definition statements in
# force about erp.SalesOrder.total}, written in the recorder's answer form (py_rc6_semantic_record.py answer_form).
# Every describe record of the corpus is counted, in OUT/counts.json, by what became of it: corpus_describes in all,
# selected, unchanged (an answer of a type whose notes and conflicts do not change), held_out_<kind>, pending_writes
# and refusals; and in_selected_types_<reason>, the records of the selected types left out (held out, read after
# writes, refused). The counts must add up to corpus_describes; semantic_as_of.st pins them all.
# For the migration case it writes OUT/erp_product.jsonl too, the requests (erp.Product at versions 8 and 9: space,
# database, version, ref and the widget's cell), and OUT/erp_product_expected.jsonl, rc6's answer at each: migrations
# (describe's, an empty list where the key is left out), elements (those named sku and code, with their aliases),
# stored and converted (the widget's stored record and the record rc6's session reads: attribute names in order and
# the string values), same (whether they are one record) and reads (what reading sku, code and name of the widget's
# version answers, through the session's Operations.attribute: one cell read at two versions whose definitions
# differ, plan Task 12a). compare compares them through compare_semantic.py.
# The M5/M6 assumptions (sku at 8; code aliased sku and one rename at 9; the widget stored with sku, read with
# code 'WID-01'; at 8, sku reads 'WID-01' and code nil; at 9, code and its alias sku read 'WID-01') are checked on
# rc6's answers before they are written.
# Prints 'selected N describes of T types in S spaces (D databases)', the counts, and 'erp versions 5, 8, 9'.
#
# The migration case (Task 10) shares the recording: every describe record of the chapter-11 spaces
# (tutorial/semantic/11_*, the database examples/tutorial/semantic/11_migrations.py builds, read at the versions before
# and after each of its migrations) that rc6 answered is a request (OUT/migration_requests.jsonl, the same fields) and
# its record the expected outcome (OUT/migration_expected.jsonl, labels in OUT/migration_labels.txt), compared on the
# key migrations only (the session's other keys are Task 11's). counts.json counts them too: migration_describes (every
# describe record of those spaces), migration_selected, migration_<reason> for those left out (held out, read after
# writes, refused), migration_with_key (the selected answers that hold migrations) and migration_refs (the distinct
# refs selected); they must add up, and the selection must hold answers with and without the key at different refs.
# Prints 'migration case: N describes at R refs, K with migrations'.
#
# compare exits 0 when every comparison is equal, 1 otherwise. Both modes need the rc6 venv (env_rc6.sh): exit 77
# without it. record takes about three minutes (the corpus).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
fail() { echo "FAIL: _rc6_statements_as_of.sh: $*"; exit 1; }
[[ $# -eq 2 ]] || { echo "usage: _rc6_statements_as_of.sh record|compare OUT"; exit 2; }
MODE="$1"
OUT="$2"

if [[ "$MODE" == compare ]]; then
    status=0
    # describe writes notes and conflicts only when there are some (compose.describe): the records are grouped by
    # which of the two keys rc6's answer holds; protoBaseST's answer must hold the same ones, and each group with
    # keys is compared on them alone.
    "$PY_RC6" -I - "$OUT" <<'PY' || status=1
import json, os, sys
out = sys.argv[1]
def read(name):
    with open(os.path.join(out, name), encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]
expected, actual = read("expected.jsonl"), read("actual.jsonl")
with open(os.path.join(out, "labels.txt"), encoding="utf-8") as f:
    labels = f.read().splitlines()
if not (len(expected) == len(actual) == len(labels)):
    sys.exit(f"{len(expected)} expected, {len(actual)} actual, {len(labels)} labels")
groups, bad = {}, 0
for e, a, label in zip(expected, actual, labels):
    if "answer" not in a:
        print(f"{label}: protoBaseST refuses {a.get('refusal')}"); bad += 1; continue
    keys = [k for k in ("notes", "conflicts") if k in e["answer"]]
    held = [k for k in ("notes", "conflicts") if k in a["answer"]]
    if keys != held:
        print(f"{label}: rc6 answers the keys {keys}, protoBaseST {held}"); bad += 1; continue
    groups.setdefault(",".join(keys), []).append((e, a, label))
for keys, rows in groups.items():
    if not keys:
        continue
    d = os.path.join(out, "group-" + keys.replace(",", "-"))
    os.makedirs(d)
    for name, column in (("expected.jsonl", 0), ("actual.jsonl", 1), ("labels.txt", 2)):
        with open(os.path.join(d, name), "w", encoding="utf-8") as f:
            for row in rows:
                f.write((row[2] if column == 2 else json.dumps(row[column], ensure_ascii=False)) + "\n")
    with open(os.path.join(d, "keys.txt"), "w") as f:
        f.write(keys)
print("describes by the keys they hold: " + ", ".join(f"{k or 'neither'} {len(v)}" for k, v in sorted(groups.items())))
sys.exit(1 if bad else 0)
PY
    for d in "$OUT"/group-*; do
        [[ -d "$d" ]] || continue
        "$PY_RC6" -I "$HERE/compare_semantic.py" "$d/expected.jsonl" "$d/actual.jsonl" --strict \
            --labels "$d/labels.txt" --call describe --keys "$(cat "$d/keys.txt")" || status=1
    done
    "$PY_RC6" -I "$HERE/compare_semantic.py" "$OUT/erp_expected.jsonl" "$OUT/erp_actual.jsonl" --strict \
        || status=1
    # The migration case: describe writes migrations only when there are some; protoBaseST's answer must hold the key
    # exactly when rc6's does, and the answers that hold it are compared on it alone.
    "$PY_RC6" -I - "$OUT" <<'PY' || status=1
import json, os, sys
out = sys.argv[1]
def read(name):
    with open(os.path.join(out, name), encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]
expected, actual = read("migration_expected.jsonl"), read("migration_actual.jsonl")
with open(os.path.join(out, "migration_labels.txt"), encoding="utf-8") as f:
    labels = f.read().splitlines()
if not (len(expected) == len(actual) == len(labels)):
    sys.exit(f"migration case: {len(expected)} expected, {len(actual)} actual, {len(labels)} labels")
bad, held = 0, []
for e, a, label in zip(expected, actual, labels):
    if "answer" not in a:
        print(f"{label}: protoBaseST refuses {a.get('refusal')}"); bad += 1; continue
    if ("migrations" in e["answer"]) != ("migrations" in a["answer"]):
        print(f"{label}: rc6 answers migrations: {'migrations' in e['answer']}, protoBaseST: {'migrations' in a['answer']}")
        bad += 1; continue
    if "migrations" in e["answer"]:
        held.append((e, a, label))
d = os.path.join(out, "group-migrations")
os.makedirs(d)
for name, column in (("expected.jsonl", 0), ("actual.jsonl", 1), ("labels.txt", 2)):
    with open(os.path.join(d, name), "w", encoding="utf-8") as f:
        for row in held:
            f.write((row[2] if column == 2 else json.dumps(row[column], ensure_ascii=False)) + "\n")
print(f"migration case: {len(held)} describes with migrations, {len(expected) - len(held)} without")
sys.exit(1 if bad or not held else 0)
PY
    # The ERP product (versions 8 and 9): describe's migrations, the sku and code elements, and the widget's stored
    # and converted records, as protoBaseST reads them (OUT/erp_product_actual.jsonl), compared strictly.
    "$PY_RC6" -I "$HERE/compare_semantic.py" "$OUT/erp_product_expected.jsonl" "$OUT/erp_product_actual.jsonl" \
        --strict || status=1
    if [[ -d "$OUT/group-migrations" ]]; then
        "$PY_RC6" -I "$HERE/compare_semantic.py" "$OUT/group-migrations/expected.jsonl" \
            "$OUT/group-migrations/actual.jsonl" --strict --labels "$OUT/group-migrations/labels.txt" \
            --call describe --keys migrations || status=1
    fi
    exit $status
fi
[[ "$MODE" == record ]] || { echo "usage: _rc6_statements_as_of.sh record|compare OUT"; exit 2; }

"$HERE/rc6_semantic_corpus.sh" "$OUT/corpus" > "$OUT/corpus.log" 2>&1 || { cat "$OUT/corpus.log"; fail "the corpus"; }
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$HERE:$PYTHONPATH_RC6" "$PY_RC6" - "$OUT" <<'PY' || fail "the selection"
import base64, collections, json, os, sys

import proto_db
from proto_db import FileStorage, ObjectSpace
from proto_db.catalog.atoms import statements_root
from proto_db.semantic import semantic, statements
from py_rc6_semantic_record import answer_form

out = sys.argv[1]
corpus = os.path.join(out, "corpus")
requests, expected, labels = [], [], []
spaces, databases, types = set(), set(), 0
# Every describe record of the corpus is counted by what became of it: selected, or left out of the selection
# (held out, by kind; read after writes; a refusal; an answer of a type whose notes and conflicts do not change),
# and the records left out of the selected types are counted apart, so that no hold-out goes unnoticed.
counts = collections.Counter()
held_in_selected = collections.Counter()
for root, _, names in sorted(os.walk(corpus)):
    if "answers.jsonl" not in names:
        continue
    space = os.path.abspath(root)
    with open(os.path.join(root, "answers.jsonl"), encoding="utf-8") as f:
        records = [(n, json.loads(line)) for n, line in enumerate(f, 1)]
    groups = collections.OrderedDict()
    left_out = collections.defaultdict(collections.Counter)
    for n, record in records:
        if record["call"] != "describe":
            continue
        counts["corpus_describes"] += 1
        key = (record["database"], record["args"]["type_name"])
        if record.get("held_out") is not None:
            reason = "held_out_" + record["held_out"]
        elif record["pending_writes"]:
            reason = "pending_writes"
        elif "answer" not in record:
            reason = "refusals"
        else:
            groups.setdefault(key, []).append((n, record))
            continue
        counts[reason] += 1
        left_out[key][reason] += 1
    for (database, type_name), group in groups.items():
        views = {json.dumps([r["answer"].get("notes"), r["answer"].get("conflicts")], sort_keys=True)
                 for _, r in group}
        if len({r["ref"] for _, r in group}) < 2 or len(views) < 2:
            counts["unchanged"] += len(group)
            continue
        held_in_selected.update(left_out[(database, type_name)])
        types += 1
        spaces.add(space)
        databases.add((space, database))
        for n, r in group:
            requests.append({"space": space, "database": database, "ref": r["ref"], "type_name": type_name})
            expected.append({"answer": r["answer"], "members": r["members"]})
            labels.append(f"{os.path.relpath(root, corpus)}:{n} describe {type_name} {r['source']}")
if not requests:
    sys.exit("no database of the corpus changes a type's notes or conflicts between two versions")
for name, rows in (("requests.jsonl", requests), ("expected.jsonl", expected)):
    with open(os.path.join(out, name), "w", encoding="utf-8") as f:
        for row in rows:
            f.write(json.dumps(row, ensure_ascii=False) + "\n")
with open(os.path.join(out, "labels.txt"), "w", encoding="utf-8") as f:
    f.write("".join(label + "\n" for label in labels))
# The migration case: every describe record of the chapter-11 spaces, answered or counted by what left it out.
migration = {"requests": [], "expected": [], "labels": []}
for root, _, names in sorted(os.walk(corpus)):
    if "answers.jsonl" not in names or not os.path.relpath(root, corpus).startswith("tutorial/semantic/11_"):
        continue
    with open(os.path.join(root, "answers.jsonl"), encoding="utf-8") as f:
        for n, line in enumerate(f, 1):
            record = json.loads(line)
            if record["call"] != "describe":
                continue
            counts["migration_describes"] += 1
            if record.get("held_out") is not None:
                counts["migration_held_out_" + record["held_out"]] += 1
            elif record["pending_writes"]:
                counts["migration_pending_writes"] += 1
            elif "answer" not in record:
                counts["migration_refusals"] += 1
            else:
                migration["requests"].append({"space": os.path.abspath(root), "database": record["database"],
                                              "ref": record["ref"], "type_name": record["args"]["type_name"]})
                migration["expected"].append({"answer": record["answer"], "members": record["members"]})
                migration["labels"].append(f"{os.path.relpath(root, corpus)}:{n} describe "
                                           f"{record['args']['type_name']} {record['source']}")
for name in ("requests", "expected"):
    with open(os.path.join(out, f"migration_{name}.jsonl"), "w", encoding="utf-8") as f:
        for row in migration[name]:
            f.write(json.dumps(row, ensure_ascii=False) + "\n")
with open(os.path.join(out, "migration_labels.txt"), "w", encoding="utf-8") as f:
    f.write("".join(label + "\n" for label in migration["labels"]))
with_key = [r for r, e in zip(migration["requests"], migration["expected"]) if "migrations" in e["answer"]]
without = [r for r, e in zip(migration["requests"], migration["expected"]) if "migrations" not in e["answer"]]
counts["migration_selected"] = len(migration["requests"])
counts["migration_with_key"] = len(with_key)
counts["migration_refs"] = len({r["ref"] for r in migration["requests"]})
if counts["migration_describes"] != counts["migration_selected"] + sum(
        n for k, n in counts.items() if k.startswith("migration_held_out_") or k in ("migration_pending_writes",
                                                                                  "migration_refusals")):
    sys.exit(f"the migration case's describe records do not add up: {dict(counts)}")
if not with_key or not without:
    sys.exit("the migration case holds no describe with migrations, or none without")
views = {json.dumps(e["answer"].get("migrations"), sort_keys=True) for e in migration["expected"]}
if len(views) < 3 or counts["migration_refs"] < 2:
    sys.exit(f"the migration case does not read versions before and after its migrations: {len(views)} views")
print(f"migration case: {len(migration['requests'])} describes at {counts['migration_refs']} refs, "
      f"{len(with_key)} with migrations")
counts.update({"selected": len(requests), "types": types, "spaces": len(spaces), "databases": len(databases)})
counts.update({"in_selected_types_" + reason: n for reason, n in held_in_selected.items()})
with open(os.path.join(out, "counts.json"), "w", encoding="utf-8") as f:
    json.dump(dict(sorted(counts.items())), f)
if counts["corpus_describes"] != sum(n for k, n in counts.items() if k in ("selected", "unchanged", "pending_writes",
                                                                         "refusals") or k.startswith("held_out_")):
    sys.exit(f"the describe records do not add up: {dict(counts)}")
print(f"selected {len(requests)} describes of {types} types in {len(spaces)} spaces ({len(databases)} databases)")
print("counts " + json.dumps(dict(sorted(counts.items()))))

erp = os.path.join(corpus, "model", "erp", "space")
# The session reads the database's registry: the ERP modules of the archive's examples/tutorial, under the mapping
# the builder passed (the corpus's _run.json of the space).
archive = os.path.dirname(os.path.dirname(os.path.abspath(proto_db.__file__)))
sys.path[:0] = [os.path.join(archive, "examples", "tutorial"), os.path.join(archive, "docs", "kit", "semantic")]
with open(os.path.join(os.path.dirname(erp), "_run.json"), encoding="utf-8") as f:
    mapping = json.load(f)["spaces"]["space"]["mapping"]
space = ObjectSpace(FileStorage(erp), modules_mapping=mapping)
try:
    db = space.open_database("erp")
    entries = {entry.version: entry for entry in db.history()}
    with open(os.path.join(out, "erp_requests.jsonl"), "w", encoding="utf-8") as r, \
         open(os.path.join(out, "erp_expected.jsonl"), "w", encoding="utf-8") as e:
        for version in (5, 8, 9):
            snapshot = db.snapshot_at(entries[version])
            items = statements.statement_items(statements_root(snapshot._root.objects))
            total = [item for item in statements.in_force(items)
                     if item["kind"] == "definition" and item["subject"] == "erp.SalesOrder.total"]
            r.write(json.dumps({"space": os.path.abspath(erp), "database": "erp",
                                "ref": base64.b64encode(snapshot.ref).decode("ascii"), "version": version}) + "\n")
            e.write(json.dumps({"answer": answer_form({"items": items, "total_definitions": total}),
                                "members": None}, ensure_ascii=False) + "\n")
    # The M5/M6 assumptions of the migration case: erp.Product described at versions 8 and 9 (its sku and code
    # elements, and its migrations), and the widget's stored record and its conversion as rc6's session reads it.
    def form_of(record):
        # A record's attribute names in its order, and the values that are strings (its collections are
        # compared by name only: a conversion moves them, unchanged).
        state = record._state()
        return {"keys": list(state.keys()), "strings": {k: v for k, v in state.items() if isinstance(v, str)}}
    def read_of(s, version, name):
        # What reading the attribute name of the widget's version answers (Operations.attribute, as version[name]
        # reads it): the one-cell-at-two-versions case of plan Task 12a.
        try:
            return {"answer": s._operations().attribute(version, name)}
        except proto_db.errors.ProtoDBError as e:
            return {"refusal": {"class": type(e).__name__, "text": str(e)}}
    product, product_expected = [], []
    for version in (8, 9):
        snapshot = db.snapshot_at(entries[version])
        s = semantic(snapshot)
        described = s.describe("erp.Product")
        widget = s.query({"from": ["extent", "erp.Product"],
                          "where": ["==", ["attr", "name"], ["const", "widget"]]}, members=True)["members"]
        if len(widget) != 1:
            sys.exit(f"erp version {version}: {len(widget)} widgets")
        widget = widget[0]
        stored = widget.entity.get(snapshot)           # the cell's record as stored, before any conversion
        product.append({"space": os.path.abspath(erp), "database": "erp", "version": version,
                        "ref": base64.b64encode(snapshot.ref).decode("ascii"), "cell": widget.entity.name})
        product_expected.append({
            "migrations": described.get("migrations", []),
            "elements": [{"name": a["name"], "aliases": a.get("aliases")}
                         for a in described["attributes"] if a["name"] in ("sku", "code")],
            "stored": form_of(stored), "converted": form_of(widget.record), "same": widget.record is stored,
            "reads": {name: read_of(s, widget, name) for name in ("sku", "code", "name")}})
    # The assumptions themselves, on rc6's answers: a change of the archive or of build_erp.py that breaks them
    # stops the recording here rather than passing unnoticed.
    v8, v9 = product_expected
    if not (v8["elements"] == [{"name": "sku", "aliases": None}] and v8["migrations"] == []
            and v9["elements"] == [{"name": "code", "aliases": ["sku"]}] and len(v9["migrations"]) == 1
            and v9["migrations"][0]["op"] == "rename" and v9["migrations"][0]["state"] == "declared"
            and v9["migrations"][0]["from"]["name"] == "sku" and v9["migrations"][0]["to"]["name"] == "code"
            and v9["stored"]["strings"].get("sku") == "WID-01" and "code" not in v9["stored"]["keys"]
            and v9["converted"]["strings"].get("code") == "WID-01" and "sku" not in v9["converted"]["keys"]
            and v8["same"] and not v9["same"]
            and v8["reads"]["sku"] == {"answer": "WID-01"} and v8["reads"]["code"] == {"answer": None}
            and v9["reads"]["code"] == {"answer": "WID-01"} and v9["reads"]["sku"] == {"answer": "WID-01"}):
        sys.exit(f"the ERP database breaks the migration case's assumptions: {product} {product_expected}")
    with open(os.path.join(out, "erp_product.jsonl"), "w", encoding="utf-8") as f:
        for row in product:
            f.write(json.dumps(row, ensure_ascii=False) + "\n")
    with open(os.path.join(out, "erp_product_expected.jsonl"), "w", encoding="utf-8") as f:
        for answer in product_expected:
            f.write(json.dumps({"answer": answer_form(answer), "members": None}, ensure_ascii=False) + "\n")
finally:
    space.close()
print("erp versions 5, 8, 9")
PY
