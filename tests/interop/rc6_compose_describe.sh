#!/usr/bin/env bash
# The composition's describe against proto_db v2.0.0rc6's semantic session (plan phase 3, Task 8 Step 4):
#   rc6_compose_describe.sh
# rc6_semantic_corpus.sh records, in a mktemp -d directory, what rc6's semantic session answers over the rc6
# corpus. Every describe record is replayed here through the composition alone: _st_rc6_compose_describe.st reads
# the catalog the version stores (PBCatalogModel fromAtoms:) and describes the type (PBComposition describe:in:),
# one process per space, writing each outcome through PBSemanticJson.
#
# rc6's session adds to compose.describe keys the composition does not hold: the statements' notes and conflicts
# (Task 9), and migrations, key_level, reports, write_reports and not_computed (Task 11). Those keys are left
# out of the comparison and counted. The other keys of each record are compared strictly: the records are grouped
# by that key set, compare_semantic.py --strict --keys <the set> compares each group, and a group whose answers
# hold a key set other than the recorded one (a key compose.describe adds or drops) fails here first.
# Records held out by the corpus (q4, pending_writes) are counted and printed, never failed and never silent; a
# record held out for another reason (a kind this script does not know) fails the run.
#
# The pinned counts: DESCRIBES describe records in the corpus, COMPARED of them compared, HELD_OUT_Q4 held out as
# q4 (0 since gate answer Q4, decision P3-30; 30 before, the describes of the databases that list library_model or
# erp_priced, which the composition reads from the stored catalog and now compares), PENDING_WRITES not compared as
# calls over uncommitted writes (phase 5, Task 17, decision P5-44: the describes of the corpus's pending group whose
# transaction had staged writes the answer reads; no ref holds those writes, so rc6_semantic_replay.sh answers them
# over protoBaseST transactions; 0 before Task 17, when DESCRIBES and COMPARED were 1646). A recorder that answers
# more or fewer, or a corpus that compares or holds out another number, fails the run.
# Prints 'compared N describes' and 'rc6 compose describe ok'. Exits 0 when every compared record is equal, 1
# otherwise. Needs the rc6 venv (env_rc6.sh): exit 77 without it. The corpus takes about two minutes.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
DESCRIBES=1819
COMPARED=1801
HELD_OUT_Q4=0
PENDING_WRITES=18
HELD_OUT_KINDS="q4"
SESSION_KEYS="notes,conflicts,migrations,key_level,reports,write_reports,not_computed"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

if [[ -n "${RC6_CORPUS:-}" ]]; then
    # A corpus recorded by rc6_semantic_corpus.sh in this run of a caller (never a remembered one: the caller made it).
    CORPUS="$RC6_CORPUS"
else
    "$HERE/rc6_semantic_corpus.sh" "$TMP/corpus" || fail "rc6_semantic_corpus.sh could not record the corpus"
    CORPUS="$TMP/corpus"
fi

mkdir -p "$TMP/replay"
PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I - "$CORPUS" "$TMP/replay" "$DESCRIBES" "$SESSION_KEYS" "$COMPARED" \
        "$HELD_OUT_Q4" "$HELD_OUT_KINDS" "$PENDING_WRITES" <<'PY' || fail "the describe records could not be selected"
import collections, json, os, sys

corpus, replay, pinned, session, pinned_compared, pinned_q4, kinds, pinned_pending = sys.argv[1:]
session = set(session.split(","))
kinds = set(kinds.split(","))
files = sorted(os.path.join(root, "answers.jsonl") for root, _, names in os.walk(corpus) if "answers.jsonl" in names)
if not files:
    sys.exit("the corpus holds no answers.jsonl")
counts = collections.Counter()
excluded = collections.Counter()
spaces = []
for n, path in enumerate(files, 1):
    space = os.path.relpath(os.path.dirname(path), corpus)
    requests, groups = [], collections.OrderedDict()
    with open(path, encoding="utf-8") as f:
        for line_no, line in enumerate(f, 1):
            record = json.loads(line)
            if record["call"] != "describe":
                continue
            counts["selected"] += 1
            if record.get("held_out") is not None:
                if record["held_out"] not in kinds:
                    sys.exit(f"{space}:{line_no}: a describe held out as {record['held_out']!r}, a kind this script "
                             f"does not know ({sorted(kinds)})")
                counts["held_out_" + record["held_out"]] += 1
                continue
            if record["pending_writes"]:
                counts["pending"] += 1
                continue
            if "answer" in record:
                keys = sorted(set(record["answer"]) - session)
                for key in set(record["answer"]) & session:
                    excluded[key] += 1
                expected = {"answer": record["answer"], "members": record["members"]}
                group = ",".join(keys)
            else:
                expected = {"refusal": record["refusal"], "members": record["members"]}
                group = ""
            groups.setdefault(group, []).append(
                (len(requests), expected, f"{space}:{line_no} describe {record['source']}"))
            requests.append({"database": record["database"], "ref": record["ref"],
                             "type_name": record["args"]["type_name"]})
            counts["compared"] += 1
    if requests:
        out = os.path.join(replay, str(n))
        os.makedirs(out)
        with open(os.path.join(out, "requests.jsonl"), "w", encoding="utf-8") as f:
            f.write("".join(json.dumps(r, ensure_ascii=False) + "\n" for r in requests))
        with open(os.path.join(out, "groups.json"), "w", encoding="utf-8") as f:
            json.dump([[group, rows] for group, rows in groups.items()], f, ensure_ascii=False)
        spaces.append(f"{n}\t{space}\n")
with open(os.path.join(replay, "spaces.tsv"), "w", encoding="utf-8") as f:
    f.write("".join(spaces))
with open(os.path.join(replay, "counts.json"), "w", encoding="utf-8") as f:
    json.dump({"counts": counts, "excluded": excluded}, f)
if counts["selected"] != int(pinned):
    sys.exit(f"the corpus holds {counts['selected']} describe records, and {pinned} are pinned")
if counts["compared"] != int(pinned_compared) or counts["held_out_q4"] != int(pinned_q4) \
        or counts["pending"] != int(pinned_pending):
    sys.exit(f"the corpus compares {counts['compared']} describes, holds out {counts['held_out_q4']} as q4 and"
             f" {counts['pending']} over uncommitted writes; {pinned_compared}, {pinned_q4} and {pinned_pending} are"
             f" pinned")
PY

differ=0
while IFS=$'\t' read -r n space; do
    dir="$TMP/replay/$n"
    if ! "$PROTOST" "$HERE/_st_rc6_compose_describe.st" "$CORPUS/$space" "$dir/requests.jsonl" "$dir/actual.jsonl" \
            > "$dir/st.log" 2>&1 || [[ "$(cat "$dir/st.log")" != "st rc6 compose describe ok" ]]; then
        cat "$dir/st.log"; fail "$space: _st_rc6_compose_describe.st could not describe the space's types"
    fi
    # Split expected and actual by group; a group's answers must hold exactly its key set.
    PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I - "$dir" "$SESSION_KEYS" <<'PY' || { differ=$((differ + 1)); continue; }
import json, os, sys
d, session = sys.argv[1], set(sys.argv[2].split(","))
actual = [json.loads(line) for line in open(os.path.join(d, "actual.jsonl"), encoding="utf-8")]
groups = json.load(open(os.path.join(d, "groups.json"), encoding="utf-8"))
bad = 0
for g, (keys, rows) in enumerate(groups):
    gd = os.path.join(d, f"g{g}")
    os.makedirs(gd)
    with open(os.path.join(gd, "expected.jsonl"), "w", encoding="utf-8") as e, \
         open(os.path.join(gd, "actual.jsonl"), "w", encoding="utf-8") as a, \
         open(os.path.join(gd, "labels.txt"), "w", encoding="utf-8") as l:
        for index, expected, label in rows:
            got = actual[index]
            if keys and "answer" in got and sorted(set(got["answer"]) - session) != keys.split(","):
                print(f"{label}: compose.describe answers the keys {sorted(got['answer'])}, rc6 {keys}")
                bad += 1
            e.write(json.dumps(expected, ensure_ascii=False) + "\n")
            a.write(json.dumps(got, ensure_ascii=False) + "\n")
            l.write(label.replace("\n", " ") + "\n")
    with open(os.path.join(gd, "keys.txt"), "w") as f:
        f.write(keys)
with open(os.path.join(d, "ngroups.txt"), "w") as f:
    f.write(str(len(groups)))
sys.exit(1 if bad else 0)
PY
    g=0
    while [[ $g -lt $(cat "$dir/ngroups.txt") ]]; do
        gd="$dir/g$g"
        KEYS_ARGS=()
        [[ -s "$gd/keys.txt" ]] && KEYS_ARGS=(--keys "$(cat "$gd/keys.txt")")
        if ! "$PY_RC6" -I "$HERE/compare_semantic.py" "$gd/expected.jsonl" "$gd/actual.jsonl" --strict \
                --labels "$gd/labels.txt" --call describe "${KEYS_ARGS[@]}" > "$gd/compare.log" 2>&1; then
            grep -v '^NOTE: ' "$gd/compare.log"; differ=$((differ + 1))
        fi
        g=$((g + 1))
    done
done < "$TMP/replay/spaces.tsv"

"$PY_RC6" -I - "$TMP/replay/counts.json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
c, x = data["counts"], data["excluded"]
print(f"compared {c.get('compared', 0)} describes of {c['selected']}")
for key in sorted(k for k in c if k.startswith("held_out_")):
    print(f"held out ({key[9:]}): {c[key]}")
print(f"held out (pending_writes): {c.get('pending', 0)}")
for key in sorted(x):
    print(f"session key left out ({key}): {x[key]} answers")
PY
[[ $differ -eq 0 ]] || fail "$differ comparison(s) differ from proto_db v2.0.0rc6"
echo "rc6 compose describe ok"
