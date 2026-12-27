#!/usr/bin/env bash
# Helper (never run as a test): the rc6 half of the record-writer tests (phase 5, Task 5).
#   _rc6_record_writers.sh features F | evolved | texts | refuse DIR N | read DIR DB
# runs py_rc6_record_writers.py under the rc6 venv (its usage says what each answers). Exit 77 without the rc6 venv
# (env_rc6.sh); otherwise the script's exit status.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_rc6_record_writers.py" "$@"
