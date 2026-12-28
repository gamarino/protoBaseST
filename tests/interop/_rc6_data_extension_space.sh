#!/usr/bin/env bash
# Helper (never run as a test): the rc6 half of tests/unit/data_types_write.st's data-extension checks (phase 5,
# Task 14 fix round 1).
#   _rc6_data_extension_space.sh write DIR   proto_db v2.0.0rc6 writes, in DIR, a data type, its data extension and
#                                            another data type (py_rc6_data_extension_space.py write)
# Exit 77 without the rc6 venv (env_rc6.sh); otherwise the script's exit status.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_rc6_data_extension_space.py" "$@"
