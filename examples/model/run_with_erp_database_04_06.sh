#!/usr/bin/env bash
# The test of model chapters M4 to M6: runs examples/model/run_with_erp_database.sh for chapters 04 05 06 (one of the two
# runner entries of that script, finding L248 of the phase-3 final review; see its header).
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run_with_erp_database.sh" 04 05 06
