"_group_mode.st: the group mode of the unit tests (rc6 tests/support/modes.py, phase 4 Task 10; a helper: the
 runner never runs files whose name starts with _). Before the entries a round took are built, a filler commit
 (the root 'n' of the database 'filler', never the test's own) is prepared and published first in that round,
 so each commit of the test is the round's second entry: the root it finds is the filler's, never its
 pre-pass's R0, and it is validated by the diff R0 -> R1 (R65) and reapplied on R1 (R32), whatever the test's
 sequence. Deterministic: the filler is made inside the round (PBTransaction >> _commitThrough:), no thread, no
 wait. A filler that does not land fails the round's entries (rc6: the group mode never degrades silently to a
 one-commit round).

  GroupModeSpace       a space in the group mode (PBObjectSpace subclass); fillers answers the fillers made
  GroupModePublisher   the publisher that puts the filler first; its space answers _nextFiller (a space of
                       another class may use it, as precondition_sets.st's probing space does)
 The tests subclass GroupModeSpace under their own names. tests/conformance/_scenario_ops.st keeps its own copy:
 the conformance tests run with tests/conformance, not tests/unit, as their directory."
Import from: 'protobase'.

PBObjectSpace subclass: #GroupModeSpace instanceVariableNames: 'fillers'.
GroupModeSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (self _publisherClass space: self).
"The publisher class of the space's rounds: GroupModePublisher, or a subclass of it a subclass of the space names
 (_credit_experiment.st's timed group space; fix wave, ledger line 299: the fillers stay private to this file)."
GroupModeSpace >> _publisherClass
  ^ GroupModePublisher.
GroupModeSpace >> fillers
  ^ fillers value.
GroupModeSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.
PBPublisher subclass: #GroupModePublisher.
GroupModePublisher >> publishGroup: entries
  | filler results |
  (entries anySatisfy: [:e | e transaction notNil]) ifFalse: [^ super publishGroup: entries].
  filler := (space openDatabase: 'filler') newTransaction.
  filler setRootObject: 'n' value: space _nextFiller.
  filler _commitThrough: [:entry |
    results := super publishGroup: { entry } , entries.
    (results first == true or: [results first == #locked]) ifFalse: [
      ^ (Array new: entries size) atAllPut: (PBUnexpectedError new messageText:
        'group mode: the filler commit did not land (' , results first printString , ')'); yourself]].
  ^ results allButFirst.
