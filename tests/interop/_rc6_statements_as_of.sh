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
# Prints 'selected N describes of T types in S spaces (D databases)', the counts, and 'erp versions 5, 8, 9'.
#
# compare exits 0 when both comparisons are equal, 1 otherwise. Both modes need the rc6 venv (env_rc6.sh): exit 77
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
    exit $status
fi
[[ "$MODE" == record ]] || { echo "usage: _rc6_statements_as_of.sh record|compare OUT"; exit 2; }

"$HERE/rc6_semantic_corpus.sh" "$OUT/corpus" > "$OUT/corpus.log" 2>&1 || { cat "$OUT/corpus.log"; fail "the corpus"; }
PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$HERE:$PYTHONPATH_RC6" "$PY_RC6" - "$OUT" <<'PY' || fail "the selection"
import base64, collections, json, os, sys

from proto_db import FileStorage, ObjectSpace
from proto_db.catalog.atoms import statements_root
from proto_db.semantic import statements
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
space = ObjectSpace(FileStorage(erp))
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
finally:
    space.close()
print("erp versions 5, 8, 9")
PY
