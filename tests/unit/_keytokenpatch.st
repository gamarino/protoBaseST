"-- _keytokenpatch.st: rc6's mock of constraints.key_token, for the cases that name it (phase 5, Task 16) --

rc6 test_an_end_the_commit_did_not_change_is_not_recounted patches proto_db.semantic.constraints.key_token to raise
(mock.patch.object(constraints, 'key_token', side_effect=AssertionError('recounted'))) around one commit. A case
step that names the patch ('patched': 'key_token', tests/fixtures/uml_cases.json) runs with EntityCases patched
answering 'key_token' (_entitycases.st _patchedStep:); importing this file redefines
PBConstraints class >> keyToken:relationship:key:atom:reader: to refuse then (PBValidationError 'recounted', rc6's
ProtoValidationError of the same text in py_rc6_entity_writes.py), and to answer what constraints.st answers
otherwise: the body below is constraints.st's, the refusal first. Outside such a step it behaves as constraints.st's.
A file that imports it restores the method with constraints.st's body when it ends (uml_writes_keys.st), or ends
its process with it in place (the mode files, _task16modes.st). Never run as a test on its own (the runner skips
files starting with '_')."
Import from: 'protobase'.
Import from: '_entitycases'.

PBConstraints class >> keyToken: aModel relationship: aRelationship key: aKey atom: anAtom reader: aReader
  | entity token |
  EntityCases patched = 'key_token' ifTrue: [^ PBValidationError signal: 'recounted'].
  entity := (aModel at: 'entities') at: aRelationship.
  token := OrderedCollection new.
  aKey do: [:name | | value element |
    value := PBExpressionEvaluator evaluate: { 'attr'. name } element: anAtom reader: aReader.
    (self _absent: value) ifTrue: [^ nil].
    element := self declared: entity name: name.
    (element notNil and: [element includesKey: 'target'])
      ifTrue: [| cell |
        cell := self roleCell: value.
        cell isNil ifTrue: [^ nil].
        token addLast: { #cell. cell }]
      ifFalse: [token addLast: { #value. PBKeys exactToken: value }]].
  ^ token asArray.
