"""proto_db v2.0.0rc6's side of tests/unit/attribution_order_to_py.st (phase 5 fix wave, final review F8): the bytes of the
statements protoBaseST stamped with an attribution given in the caller's order, against the bytes rc6 writes for it.

Usage: python py_rc6_attribution_order.py SPACE DATABASE EXPECT_JSON

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh). SPACE is only read.
EXPECT_JSON is a JSON list of [subject, [[name, value], ...]]: for each statement subject, the attribution its
transaction was given, in the order the caller gave it.

For each stored Statement of the last version of DATABASE whose subject EXPECT_JSON names, rc6 reads the record's
stored bytes (FileStorage.get_record: the msgpack payload) and builds the bytes it would write itself: the same
payload with its field 'attribution' replaced by what rc6's commit stamps (transactions.py:4167: the value of
_checked_attribution(attribution), that is dict(attribution), encoded by core.codec.encode_value), packed as
FileStorage.push_atom packs (msgpack.packb, use_bin_type=True). It prints one line per subject:

    <subject> stored=<the stored attribution's names, in their stored order> same_bytes=<true|false> repack=<true|false>

same_bytes says whether the stored record is, byte for byte, the record rc6 builds for that caller's attribution;
repack whether the stored payload, unpacked and packed again unchanged, gives its own bytes (the comparison's own
control). Exit 0 when every subject was found; 1 otherwise.
"""
from __future__ import annotations

import json
import sys


def main(argv: list) -> int:
    if len(argv) != 3:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    import msgpack
    from proto_db import FileStorage, ObjectSpace
    from proto_db.core.codec import encode_value
    from proto_db.transactions import _checked_attribution
    expect = json.loads(argv[2])
    storage = FileStorage(argv[0])
    space = ObjectSpace(storage)
    try:
        db = space.open_database(argv[1])
        snapshot = db.snapshot_at(db.history()[0])
        root = snapshot.get_root_object("__semanticStatements")
        records = {record._state()["subject"]: record for _key, record in root.items()}
        found = 0
        for subject, pairs in expect:
            record = records.get(subject)
            if record is None:
                print(f"FAIL: no statement about {subject!r}", file=sys.stderr)
                continue
            found += 1
            _kind, raw = storage.get_record(record.atom_pointer)
            payload = msgpack.unpackb(raw, raw=False)
            stored = [name for name, _value in payload["s"]["attribution"]["@map"]]
            repack = msgpack.packb(payload, use_bin_type=True) == bytes(raw)
            caller = dict((name, value) for name, value in pairs)
            payload["s"]["attribution"] = encode_value(_checked_attribution(caller) or {}, None)
            same = msgpack.packb(payload, use_bin_type=True) == bytes(raw)
            print(f"{subject} stored={','.join(stored)} same_bytes={str(same).lower()} repack={str(repack).lower()}")
    finally:
        space.close()
    return 0 if found == len(expect) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
