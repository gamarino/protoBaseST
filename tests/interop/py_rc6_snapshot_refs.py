"""proto_db v2.0.0rc6 writes a database with two versions in the space <directory> and prints, for each
version (newest first), two lines that tests/interop/rc6_snapshot_refs.sh compares with protoBaseST:

    <version> <base64 of Snapshot.ref> <sorted root names, comma separated>
    <version> <semantic(snapshot).version()["ref"]> <sorted root names, comma separated>

The second is asserted here to be the first (the semantic session's version() answers {"number", "ref"},
the ref being the base64 of the version's reference: proto_db/semantic/session.py).
rc6 writes the space root at version 7 whatever the content, so protoBaseST may only read it."""
import base64
import sys

from proto_db import FileStorage, ObjectSpace
from proto_db.semantic import semantic

space = ObjectSpace(FileStorage(sys.argv[1]))
try:
    db = space.new_database("db")
    tx = db.new_transaction()
    tx.set_root_object("alpha", 1)
    tx.commit()
    tx = db.new_transaction()
    tx.set_root_object("beta", "two")
    tx.commit()
    for entry in db.history():
        snapshot = db.snapshot_at(entry)
        text = base64.b64encode(snapshot.ref).decode("ascii")
        roots = ",".join(sorted(snapshot.root_names))
        version = semantic(snapshot).version()
        assert version["ref"] == text, (version, text)
        assert version["number"] == entry.version, (version, entry.version)
        print(entry.version, text, roots)
        print(version["number"], version["ref"], roots)
finally:
    space.close()
