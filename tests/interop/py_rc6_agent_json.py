"""rc6's answers to the agent's JSON functions that no recorded agent call reaches (phase 3, final fix wave), for
tests/unit/agent_internals.st:

    py_rc6_agent_json.py SPACE

prints one JSON line per case, in a fixed order (the test pins them by count and SHA-256 through rc6_pin.py):

- {"case": "to_json_record", "class", "text"}: the refusal of to_json([record]) (finding L204, rc6
  test_to_json_refuses_a_record) for the first cell (by name) of acme.core.Company's records in the current version
  of the database "acme" of SPACE (the demo's), read raw with Transaction.get_mutable as the rc6 test reads it, the
  space opened with the kit's acme_sales (docs/kit/semantic, on PYTHONPATH_RC6) as the demo writes it;
- {"case": "from_json_time", "input", "answer"} or {..., "refusal": {"class", "text"}}: to_json(from_json({"time":
  input})) for each input of TIMES (finding L203: a time with a UTC offset, as time.fromisoformat reads it).
"""
import json
import sys

from proto_db.agent.operations import from_json, to_json
from proto_db.errors import ProtoDBError
from proto_db.storage.file import FileStorage
from proto_db.transactions import ObjectSpace

TIMES = ["10:30", "10:30:15", "10:30:15.250", "10:30Z", "10:30:15+02:00", "23:59:59.000001-03:30", "10:30+0200",
         "25:00"]


def main(space_dir):
    space = ObjectSpace(FileStorage(space_dir), modules_mapping={"acme_sales": "docs.kit.semantic.acme_sales"})
    try:
        tr = space.open_database("acme").new_transaction()
        try:
            cell = sorted(n for n in tr.mutable_names() if n.startswith("acme.core.Company#"))[0]
            try:
                to_json([tr.get_mutable(cell)])
            except ProtoDBError as e:
                print(json.dumps({"case": "to_json_record", "class": type(e).__name__, "text": str(e)}))
            else:
                sys.exit("to_json answered for a record")
        finally:
            tr.abort()
    finally:
        space.close()
    for text in TIMES:
        try:
            line = {"answer": to_json(from_json({"time": text}))}
        except ProtoDBError as e:
            line = {"refusal": {"class": type(e).__name__, "text": str(e)}}
        print(json.dumps({"case": "from_json_time", "input": text, **line}, sort_keys=True))


main(sys.argv[1])
