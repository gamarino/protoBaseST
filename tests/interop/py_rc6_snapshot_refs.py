"""proto_db v2.0.0rc6 writes a database with two versions in the space <directory> and prints, one line
per version (newest first), what tests/interop/rc6_snapshot_refs.sh compares with protoBaseST:

    <version> <base64 of Snapshot.ref> <sorted root names, comma separated>

rc6 writes the space root at version 7 whatever the content, so protoBaseST may only read it."""
import base64
import sys

from proto_db import FileStorage, ObjectSpace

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
        print(entry.version, base64.b64encode(snapshot.ref).decode("ascii"), ",".join(sorted(snapshot.root_names)))
finally:
    space.close()
