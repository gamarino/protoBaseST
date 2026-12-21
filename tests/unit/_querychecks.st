"-- _querychecks.st: the replay steps the query-check tests share (plan phase 3, Task 15 and its fix round 1) --

The three tests of Task 15's recorded rc6 calls (semantic_query_checks.st: set checks, semantic_query_diagnostics.st:
set diagnostics, semantic_query_enforced.st: set enforced; ../interop/_rc6_entity_reads.sh) split one recording so
that each replay fits the runner's 600 s; their checks stay in the test files, each with its own label. Never run as
a test on its own (the runner skips files starting with '_').

  QueryChecks record: aDirectory set: aSet
      the run of ../interop/_rc6_entity_reads.sh record aDirectory aSet, its output printed
  QueryChecks recordedLine: aRun
      the run's 'recorded ...' line
  QueryChecks compare: aDirectory
      the exit code of ../interop/_rc6_entity_reads.sh compare aDirectory (compare_semantic.py --strict), its output
      printed
  QueryChecks sameJson: aDirectory key: aKey
      whether the key aKey of each query answer of aDirectory's expected.jsonl and actual.jsonl is the same JSON
      value, key order aside (semantic_query_shape.st's check)
  QueryChecks holdOutPython: aDirectory
      the number of recorded queries over a computed attribute defined in Python, which protoBaseST refuses (P3-4):
      removed from requests, expected, actual, labels and calls, and written to held.jsonl with rc6's caveats
  QueryChecks request: aPrefix in: aReplay
      the first recorded request whose label begins with aPrefix (the rc6 test's file and function)
  QueryChecks catalogsOf: aRequest replay: aReplay
      { the verified model of the version the request's since names. the verified model of the version it reads.
      its session }"
Import from: 'protobase'.
Import from: '_entityreplay'.
Import from: '../conformance/_rc6_typed_args'.

Object subclass: #QueryChecks.

QueryChecks class >> record: aDirectory set: aSet
  | run |
  run := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. aDirectory. aSet }.
  run output displayNl.
  run exitCode = 0 ifFalse: [run errorOutput displayNl].
  ^ run.

QueryChecks class >> recordedLine: aRun
  ^ aRun output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''].

QueryChecks class >> compare: aDirectory
  | run |
  run := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. aDirectory }.
  run output displayNl.
  run exitCode = 0 ifFalse: [run errorOutput displayNl].
  ^ run exitCode.

QueryChecks class >> sameJson: aDirectory key: aKey
  ^ (OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && "$PY_RC6" -I -c "$0" "$1" "$2"'.
    'import json, os, sys
d, key = sys.argv[1], sys.argv[2]
kinds = open(os.path.join(d, "calls.txt")).read().split() if os.path.exists(os.path.join(d, "calls.txt")) else None
pairs = zip(open(os.path.join(d, "expected.jsonl")), open(os.path.join(d, "actual.jsonl")))
bad = [i for i, (e, a) in enumerate(pairs) if (kinds is None or kinds[i] == "query") and "answer" in json.loads(e)
       and json.loads(e)["answer"][key] != json.loads(a)["answer"][key]]
print(bad)
sys.exit(1 if bad else 0)'.
    aDirectory. aKey }) exitCode = 0.

QueryChecks class >> holdOutPython: aDirectory
  ^ (OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I -c "$0" "$1"'.
  'import json, os, sys
d = sys.argv[1]
names = ("requests.jsonl", "expected.jsonl", "actual.jsonl", "labels.txt", "calls.txt")
rows = {n: open(os.path.join(d, n), encoding="utf-8").read().splitlines() for n in names}
held = [i for i, line in enumerate(rows["actual.jsonl"]) if "defined in Python; protoBaseST does not evaluate Python"
        in json.loads(line).get("refusal", {}).get("text", "") and "answer" in json.loads(rows["expected.jsonl"][i])]
with open(os.path.join(d, "held.jsonl"), "w", encoding="utf-8") as f:
    for i in held:
        caveats = json.loads(rows["expected.jsonl"][i])["answer"].get("caveats", [])
        f.write(json.dumps({"request": json.loads(rows["requests.jsonl"][i]), "label": rows["labels.txt"][i],
                            "expected": {"answer": {"caveats": caveats}}}, ensure_ascii=False) + "\n")
for n in names:
    open(os.path.join(d, n), "w", encoding="utf-8").write(
        "".join(line + "\n" for i, line in enumerate(rows[n]) if i not in held))
print(len(held))'.
  aDirectory }) output trimSeparators asNumber.

QueryChecks class >> request: aPrefix in: aReplay
  | labels |
  labels := (FileReference path: aReplay tree , '/labels.txt') contents lines.
  ^ (aReplay lines: 'requests.jsonl') at: ((1 to: labels size) detect: [:i | (labels at: i) beginsWith: aPrefix]).

QueryChecks class >> catalogsOf: aRequest replay: aReplay
  | session since older |
  session := aReplay sessionOf: aRequest.
  since := (Rc6TypedArgs decode: (aRequest at: 'tree')) at: 'since'.
  older := PBSemanticSession on: (session snapshot database snapshotAt: (session snapshot database history
    detect: [:entry | entry version = since])).
  ^ { older _verified. session _verified. session }.
