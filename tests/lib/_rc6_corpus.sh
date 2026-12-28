# _rc6_corpus.sh: the staleness rules of an earlier rc6 semantic recording (RC6_CORPUS), shared by
# tests/unit/_semantic_loading_part.sh and tests/interop/rc6_semantic_replay.sh (a helper sourced by them; the
# runner never runs files whose name starts with _).
#
# rc6_corpus_stale <corpus> <repo>: prints why the recording in <corpus> may not be reused and returns 1, or
# prints nothing and returns 0. A recording is reused only when its semantic_counts.json equals the pinned
# tests/conformance/vectors-semantic-answers/counts.json byte for byte (every space, call kind and count) and no
# recorder file nor builder is newer than it.
rc6_corpus_stale() {
    local corpus="$1" repo="$2" newer
    if [[ ! -f "$corpus/semantic_counts.json" ]]; then
        echo "RC6_CORPUS $corpus holds no semantic_counts.json"; return 1
    fi
    if ! cmp -s "$corpus/semantic_counts.json" "$repo/tests/conformance/vectors-semantic-answers/counts.json"; then
        echo "RC6_CORPUS $corpus: its semantic_counts.json is not the pinned counts.json (a stale or foreign recording)"
        return 1
    fi
    # The pending group's scenario, its case interpreter and its cases record too (phase 5, Task 17).
    newer="$(find "$repo/tests/interop" "$repo/examples" "$repo/tests/fixtures" -maxdepth 3 \( -name 'py_rc6_corpus.py' \
        -o -name 'py_rc6_semantic_record.py' -o -name 'rc6_semantic_corpus.sh' -o -name 'build_*.py' \
        -o -name 'rc6_corpus_scripts.tsv' -o -name 'task17_scenario.py' -o -name 'py_rc6_entity_writes.py' \
        -o -name 'pending_cases.json' \) -newer "$corpus/semantic_counts.json" -print)"
    if [[ -n "$newer" ]]; then
        echo "RC6_CORPUS $corpus is older than the recorder files $newer; record it again"; return 1
    fi
    return 0
}
