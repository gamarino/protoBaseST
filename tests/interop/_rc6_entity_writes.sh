#!/usr/bin/env bash
# Helper (never run as a test): the rc6 half of the entity-write tests of phase 5, Task 9.
#   _rc6_entity_writes.sh run CASES GROUP   proto_db v2.0.0rc6 runs the cases of GROUP in the case file CASES
#                                           (py_rc6_entity_writes.py run), the module ew_base on its path
#                                           (rc6_entity_modules); prints one JSON line per case.
# Exit 77 without the rc6 venv (env_rc6.sh); otherwise the script's exit status.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
PYTHONPATH="$PYTHONPATH_RC6:$HERE/rc6_entity_modules" "$PY_RC6" "$HERE/py_rc6_entity_writes.py" "$@"
