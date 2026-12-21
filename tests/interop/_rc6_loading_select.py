"""Selects the corpus records tests/unit/semantic_loading.st reads (plan phase 3, Task 11), so the Smalltalk side
parses three short lines, not whole answers.jsonl files (protoST splits and parses a large file slowly).

    python3 -I _rc6_loading_select.py CORPUS OUT

CORPUS is a corpus rc6_semantic_corpus.sh recorded in the same run. OUT gets three lines, each a JSON object
{database, ref, number, type_name, held_out, answered, attributes: [names] or null}:
1. library: the describe record of the library database (tutorial/semantic/01a_your_first_model/mem-0) at the newest
   version rc6 described (it lists library_model; held out for gate Q4 until its answer, decision P3-30);
2. retired: the describe record of erp.Opportunity in tutorial/semantic/11_migrations/mem-0 at the newest version;
3. kept: the same at the newest version whose answer still lists the attribute title.
A missing record is the line null. Not a test: semantic_loading.st runs it.
"""
import json
import os
import sys

corpus, out = sys.argv[1:3]


def records(space):
    with open(os.path.join(corpus, space, "answers.jsonl"), encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]


def form(record):
    if record is None:
        return None
    answer = record.get("answer")
    return {"database": record["database"], "ref": record["ref"], "number": record["number"],
            "type_name": record["args"].get("type_name"), "held_out": record.get("held_out"),
            "answered": "answer" in record,
            "attributes": None if answer is None else [a["name"] for a in answer.get("attributes", [])]}


def newest(found):
    return max(found, key=lambda r: r["number"], default=None)


library = newest([r for r in records("tutorial/semantic/01a_your_first_model/mem-0")
                  if r["call"] == "describe" and r["database"] == "library"])
opportunity = [r for r in records("tutorial/semantic/11_migrations/mem-0")
               if r["call"] == "describe" and r["args"].get("type_name") == "erp.Opportunity" and "answer" in r]
retired = newest(opportunity)
kept = newest([r for r in opportunity if "title" in [a["name"] for a in r["answer"].get("attributes", [])]])
with open(out, "w", encoding="utf-8") as f:
    for record in (library, retired, kept):
        f.write(json.dumps(form(record)) + "\n")
