"""proto_db v2.0.0rc6 writes the statements of tests/unit/statement_stamping.st itself (phase 5 fix wave, ledger line
186): the stamps that test expects are the ones rc6's own commits give, read back by py_rc6_statement_stamps.py.

Usage: python py_rc6_statement_stamp_writes.py SPACE

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh). SPACE is a new, empty
directory. For each of the databases d1 and d2, as the test's write block does: acme_sales installed (the kit's
module, mapped as rc6's tests map it), a proposal of a definition of acme.sales.Customer committed by a transaction
attributed {agent: ann}, then one transaction (attributed {agent: ann} on d1, {agent: bea, activity: review} on d2)
that accepts that proposal and proposes an example of acme.sales.Order, committed. The commits run one after the
other (rc6 has no round of two databases' commits; each database's versions are its own, so the stamps are the
same). Prints nothing; exit 0 when every commit landed.
"""
from __future__ import annotations

import os
import sys


def main(argv: list) -> int:
    if len(argv) != 1 or not os.path.isdir(argv[0]) or os.listdir(argv[0]):
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 1
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic import semantic
    space = ObjectSpace(FileStorage(argv[0]), modules_mapping={"acme_sales": "docs.kit.semantic.acme_sales"})
    try:
        ann = {"agent": "ann"}
        bea = {"agent": "bea", "activity": "review"}
        for name, attribution in (("d1", ann), ("d2", bea)):
            db = space.new_database(name)
            db.run(lambda tr: tr.install_module("acme_sales"))
            tr = db.new_transaction(attribution=ann)
            proposal = semantic(tr).propose("definition", "acme.sales.Customer", {"en": "A buyer"})
            tr.commit()
            tr = db.new_transaction(attribution=attribution)
            s = semantic(tr)
            s.accept(proposal)
            s.propose("example", "acme.sales.Order", {"en": "Order 7"})
            tr.commit()
    finally:
        space.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
