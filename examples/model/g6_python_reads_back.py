#!/usr/bin/env python3
"""The Python half of the G6 demonstration (phase 5, Task 20; the talk script is examples/model/G6.md).

Usage: python3 examples/model/g6_python_reads_back.py <space> <directory>

Run it with the rc6 interop venv's Python and PYTHONPATH holding proto_db v2.0.0rc6 (tests/interop/env_rc6.sh), as
examples/model/g6_demo.sh does, after examples/model/g6_demo.st has written the space and <directory>/requests.jsonl
and <directory>/st.jsonl.

proto_db opens the space protoBaseST extended and evolved, with no code for what protoBaseST added: the new entity
type erp.SupportTicket, the phone field of erp.Person and the rename of the ticket's subject to title exist only as
accepted statements in the database, and proto_db builds what it needs (the class of a ticket's record, the
conversion of a stored subject) from its catalog. The program imports proto_db and nothing of the model; the JSON forms come from the
recorder of the interop tests (tests/interop/py_rc6_semantic_record.py, answer_form), which is proto_db's agent
interface's own _flat form.

For each question protoBaseST recorded (requests.jsonl: label, database, ref, call, args), in order, proto_db asks
it of a session over the version the request names, ``semantic(db.snapshot_at(ref))``:
  - ``describe``: ``session.describe(type_name)``;
  - ``query``: ``session.query(from_json(tree), members=members)``, the tree read back by the agent interface's
    ``from_json``, its members moved out of the answer as the recorder moves them;
  - ``type_of``: the type name of each member of ``session.query(from_json(tree), members=True)``, the class
    proto_db built for the record (``type(version.record).__type_name__``).
It writes its outcomes to <directory>/py.jsonl, in requests.jsonl's order and st.jsonl's form, and the call kind of
each to <directory>/calls.txt (for compare_semantic.py --calls). It prints, for every question, protoBaseST's
answer and its own; it checks its own answers; its last line is 'g6 python reads back ok (N checks)', or
'g6 python reads back FAILED (...)' with exit status 1. The comparison of the two files, strict, is g6_demo.sh's.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, os.pardir, os.pardir, "tests", "interop"))

from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.agent.operations import from_json  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402
from py_rc6_semantic_record import answer_form  # noqa: E402


def _lines(path):
    with open(path, encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]


def _answer(session, call, args):
    """The outcome of one recorded question: {answer, members}."""
    members = None
    if call == "describe":
        answer = session.describe(args["type_name"])
    elif call == "query":
        answer = session.query(from_json(args["tree"]), members=args["members"] is True)
        if "members" in answer:
            members = answer_form(answer["members"])
            answer = {key: value for key, value in answer.items() if key != "members"}
    elif call == "type_of":
        found = session.query(from_json(args["tree"]), members=True)["members"]
        answer = [type(version.record).__type_name__ for version in found]
    else:
        raise SystemExit(f"g6_python_reads_back.py: no such call {call!r}")
    return {"answer": answer_form(answer), "members": members}


def _shown(call, answer):
    """What the talk shows of an answer (its JSON form): a type's meaning and attributes, or a query's rows."""
    if call == "describe":
        return [answer.get("meaning"), "attributes: " + ", ".join(a["name"] for a in answer["attributes"])]
    if call == "query":
        return [json.dumps(row, sort_keys=True) for row in answer["rows"]]
    return [", ".join(answer)]


def _names(answer):
    return [a["name"] for a in answer["attributes"]]


#: The subjects protoBaseST gave the three tickets; after the rename they read as titles.
SUBJECTS = ("An invoice shows the old address", "A delivery is late", "A second contact for the account")

#: What proto_db must answer, by the question's label: (what is checked, a function of the answer's JSON form,
#: the value expected). The same facts g6_demo.st checks of protoBaseST's answers.
CHECKS = {
    "describe erp.Person": ("erp.Person has its five attributes", _names,
                            ["name", "company", "opportunities", "quotes", "orders"]),
    "describe erp.Opportunity": ("an opportunity has an amount, a stage and an owner",
                                 lambda a: [n for n in ("amount", "stage", "owner") if n in _names(a)],
                                 ["amount", "stage", "owner"]),
    "Ann's pipeline": ("Ann's pipeline is deals 1, 2 and 4", lambda a: [row["number"] for row in a["rows"]], [1, 2, 4]),
    "Ann's pipeline total": ("Ann's pipeline totals 20000", lambda a: a["rows"][0]["sum"], "20000"),
    "describe erp.Person, proposed": ("a proposal adds no field: erp.Person has no phone yet", _names,
                                      ["name", "company", "opportunities", "quotes", "orders"]),
    "describe erp.SupportTicket": ("the new type has a number, a subject and a contact, from the data module",
                                   lambda a: [_names(a), a["provenance"][0], a["meaning"]],
                                   [["number", "subject", "contact"], "data:data",
                                    "A request for help that a contact at a customer company raises"]),
    "describe erp.Person, extended": ("erp.Person gained the phone field", _names,
                                      ["name", "company", "opportunities", "quotes", "phone", "orders"]),
    "the tickets": ("three tickets, numbered 1 to 3, with their subjects",
                    lambda a: [[row["number"], row["subject"]] for row in a["rows"]],
                    [[1, SUBJECTS[0]], [2, SUBJECTS[1]], [3, SUBJECTS[2]]]),
    "the type of each ticket": ("each is an erp.SupportTicket", lambda a: a, ["erp.SupportTicket"] * 3),
    "Lena's tickets": ("Lena raised two", lambda a: a["rows"][0]["count"], 2),
    "the contacts with a phone": ("only Lena has one", lambda a: [row["name"] for row in a["rows"]], ["Lena Ruiz"]),
    "describe erp.SupportTicket, renamed": ("the ticket has a title, and no subject", _names,
                                            ["number", "title", "contact"]),
    "the tickets, by title": ("each stored subject reads as its title",
                              lambda a: [[row["number"], row["title"]] for row in a["rows"]],
                              [[1, SUBJECTS[0]], [2, SUBJECTS[1]], [3, SUBJECTS[2]]]),
}


def main(argv):
    if len(argv) != 2 or not os.path.isfile(os.path.join(argv[0], "space.root")):
        print("usage: g6_python_reads_back.py <space> <directory>", file=sys.stderr)
        return 2
    space_dir, out_dir = argv
    requests = _lines(os.path.join(out_dir, "requests.jsonl"))
    theirs = _lines(os.path.join(out_dir, "st.jsonl"))
    if len(requests) != len(theirs) or sorted(r["label"] for r in requests) != sorted(CHECKS):
        print(f"g6 python reads back FAILED: {len(requests)} requests and {len(theirs)} answers of protoBaseST, "
              f"not one of each for the questions {sorted(CHECKS)}")
        return 1
    ours, checks, failed = [], 0, 0
    space = ObjectSpace(FileStorage(space_dir))
    try:
        sessions = {}
        print("proto_db opens the space protoBaseST extended and evolved, with no code for either")
        for request, their in zip(requests, theirs):
            key = (request["database"], request["ref"])
            if key not in sessions:
                db = space.open_database(request["database"])
                sessions[key] = semantic(db.snapshot_at(request["ref"]))
                print(f"  version {sessions[key].version()['number']}")
            outcome = _answer(sessions[key], request["call"], request["args"])
            ours.append(outcome)
            print(f"  {request['label']}:")
            for line in _shown(request["call"], their["answer"]):
                print(f"    protoBaseST: {line}")
            for line in _shown(request["call"], outcome["answer"]):
                print(f"    proto_db:    {line}")
            what, read, expected = CHECKS[request["label"]]
            checks += 1
            got = read(outcome["answer"])
            if got == expected:
                print(f"      check: {what}: ok")
            else:
                failed += 1
                print(f"      check: {what}: FAIL, expected {expected!r}, got {got!r}")
    finally:
        space.close()
    with open(os.path.join(out_dir, "py.jsonl"), "w", encoding="utf-8") as f:
        for outcome in ours:
            f.write(json.dumps(outcome) + "\n")
    with open(os.path.join(out_dir, "calls.txt"), "w", encoding="utf-8") as f:
        for request in requests:
            f.write(request["call"] + "\n")
    if failed:
        print(f"g6 python reads back FAILED ({failed} of {checks} checks)")
        return 1
    print(f"g6 python reads back ok ({checks} checks)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
