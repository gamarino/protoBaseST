"""Normalize a dump for the BASE-vs-HEAD comparison: statement ids and UUIDs are random per run; the JSON writer's
key order is a Dictionary's (hash order, not stable between runs), so a JSON text is parsed and re-written with
sorted keys; PBComposition subtypesOf: answers a Set (its order is not stable between runs at BASE either), so a
subtypes list is sorted; the canonical bytes of a model holding statement ids are random per run."""
import json, re, sys
for line in open(sys.argv[1]):
    line = re.sub(r'stmt#[0-9a-f]{32}', 'stmt#ID', line.rstrip('\n'))
    line = re.sub(r'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}', 'UUID', line)
    label, _, answer = line.partition(' => ')
    if label.endswith(' json') and answer.startswith("'") and answer.endswith("'"):
        try:
            answer = 'JSON ' + json.dumps(json.loads(answer[1:-1].replace("''", "'")), sort_keys=True)
        except ValueError:
            pass
    if label.endswith(' subtypes') and answer.startswith('L['):
        answer = 'SORTED ' + ' '.join(sorted(answer[2:-1].split(', ')))
    if label in ('migrated canonical', 'pending canonical'):
        answer = 'B(random statement ids)' if answer.startswith('B') else answer
    print(label + ' => ' + answer)
