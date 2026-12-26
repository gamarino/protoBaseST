"""ProtoBase's verifier with the ERP example's types registered (plan call C10).

Usage: python py_verify.py <directory> [--out FILE] [--register MODULE:FUNCTION]...

A bare ``python -m proto_db.tools.verify`` would read demo.erp.Invoice records as opaque
atoms. This imports examples/erp/erp_model.py (which registers demo.erp.*) and then runs
``proto_db.tools.verify.main`` unchanged; its exit status is this script's.

``--register MODULE:FUNCTION`` (repeatable) first imports MODULE from tests/interop and calls its
FUNCTION with no argument: a harness whose space holds indexes on its own key extractors registers
them so (for example ``py_index_both:register``), as the verifier validates every index. The option
is removed from the arguments the verifier receives.
"""
import importlib
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "examples" / "erp"))

import erp_model  # noqa: E402,F401  (registers demo.erp.*)
from proto_db.tools import verify  # noqa: E402


def _take_registrations(argv):
    rest, registrations = [], []
    i = 0
    while i < len(argv):
        if argv[i] == "--register":
            if i + 1 >= len(argv) or ":" not in argv[i + 1]:
                raise SystemExit("py_verify.py: --register needs MODULE:FUNCTION")
            registrations.append(argv[i + 1])
            i += 2
        else:
            rest.append(argv[i])
            i += 1
    return rest, registrations


if __name__ == "__main__":
    args, registrations = _take_registrations(sys.argv[1:])
    if registrations:
        sys.path.insert(0, str(Path(__file__).resolve().parent))
    for spec in registrations:
        module, function = spec.split(":", 1)
        getattr(importlib.import_module(module), function)()
    sys.exit(verify.main(args))
