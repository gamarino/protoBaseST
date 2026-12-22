#!/usr/bin/env bash
# The query spelling against proto_db v2.0.0rc6 (plan phase 3, Task 19; S3-Q, S3-R): every query record of the rc6
# semantic corpus, asked through the model view's spelling instead of its tree. rc6_semantic_replay.sh --kind query
# replays them with the driver _st_rc6_query_spelling.st, which spells each recorded tree with the model view's
# messages (extentOf:, from:via:, fromRoot:, where:, PBAttr, PBAggregate, orderBy:, take:, ...), checks that the
# spelling's asTree equals the recorded tree strictly (a difference is a HARNESS refusal, so the comparison fails),
# and answers the query's answer asDictionary (and its members when the record asked for them), which
# compare_semantic.py --strict compares with rc6's answer or refusal. The held-out lists, the counts and
# RC6_CORPUS are the replay's (rc6_semantic_replay.sh). Exits 0 when every record answers as rc6's, 1 otherwise,
# 77 without the rc6 venv.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
"$HERE/rc6_semantic_replay.sh" --kind query --driver "$HERE/_st_rc6_query_spelling.st" || exit 1
echo "rc6 query spelling ok"
