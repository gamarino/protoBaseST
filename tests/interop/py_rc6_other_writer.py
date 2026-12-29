"""Another writer of a file space for the rc6 driver of the entity-write cases (py_rc6_entity_writes.py, op
'other-writer-install'; phase 5, Task 19 fix round 1): in its own process, it opens the file space at argv[1], installs
the module argv[3] in the database argv[2], commits, and closes the space. A module it installs is imported in this
process only, so the driver's process has not imported it: rc6's commit there needs an import round
(transactions.py _import_for_commit), which a writer in the same process would never cause."""
import sys

import ew_chain  # noqa: F401  (the finder of the ew_chain_<k> modules)
from proto_db import FileStorage, ObjectSpace


def main(path: str, database: str, module: str) -> None:
    space = ObjectSpace(FileStorage(path))
    try:
        space.open_database(database).run(lambda tr: tr.install_module(module))
    finally:
        space.close()


if __name__ == "__main__":
    main(*sys.argv[1:4])
