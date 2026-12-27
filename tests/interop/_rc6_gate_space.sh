#!/usr/bin/env bash
# Helper (never run as a test): the rc6 half of tests/unit/semantic_write_gate.st (phase 4, Task 17).
#   _rc6_gate_space.sh write DIR        proto_db v2.0.0rc6 writes the gate space in DIR (py_rc6_gate_space.py write)
#   _rc6_gate_space.sh read DIR CELL    proto_db v2.0.0rc6 reads it back (py_rc6_gate_space.py read)
#   _rc6_gate_space.sh update DIR CELL  proto_db v2.0.0rc6 commits a semantic update of the entity of CELL
#                                       (py_rc6_gate_space.py update; tests/unit/semantic_tx_reads.st, phase 5 Task 6)
#   _rc6_gate_space.sh install DIR MODULE
#                                       proto_db v2.0.0rc6 installs MODULE into 'erp' and prints its refusal
#                                       (py_rc6_gate_space.py install; tests/unit/semantic_install.st, phase 5 Task 8)
# The rc6 venv runs it with the tutorial modules on its path (examples/tutorial, which setup_venv_rc6.sh extracts).
# Exit 77 without the rc6 venv (env_rc6.sh); otherwise the script's exit status.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
PYTHONPATH="$PYTHONPATH_RC6:$HERE/.venv-rc6/protobase/examples/tutorial" "$PY_RC6" "$HERE/py_rc6_gate_space.py" "$@"
