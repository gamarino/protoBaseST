"EXPECT: ok 57"
"Units, key ranges, tokens and the conflict's unit (phase 4, Task 6; proto_db v2.0.0rc6
 proto_db/preconditions.py Unit, KeyRange, token, same_token, and proto_db/errors.py
 ProtoConflictError; ported from tests/unit/test_preconditions_core.py, test_errors.py,
 test_transactions.py and test_mutable_object.py; rc6 spec R6 to R9, R36; decisions P4-6, P4-24).

 - PBUnit kind:root:key:index: is a value: equal units have equal hashes, and an initialised unit
   cannot be set again. Its key is identified as the collection identifies it (rc6's Python equality
   of Unit keys, with ExactKey for a bool): by order key, so 10 and 10.0 are one unit (one key of two
   forms, rc6 test_precondition_dictionary.py:313), true and 1 are two (decision P4-24). The forms
   are told apart by the unit's expected token (R6), never by the unit.
 - asDictionary is the notation of rc6's conformance _unit: kind, root, key and index, without key
   for a #range unit and without index when it is nil (pre-flight F26).
 - PBTokens of: is the token (R6): #absent, an atom's storage pointer (never loaded), else the exact
   token, with the atoms' pointers when the value holds atoms. same:as: compares two tokens by value
   (R7: no version numbers).
 - PBConflictError carries unit and database (R36, P4-6); a copy keeps them.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.

PBAtom subclass: #CountedAtom.
CountedAtom class >> typeName
  ^ 'acme.units.CountedAtom'.
"A storage double that counts its loads: a token never loads a stub."
Object subclass: #CountingStorage instanceVariableNames: 'loads'.
CountingStorage >> loads
  ^ loads ifNil: [0].
CountingStorage >> loadAt: aPointer expecting: aTag
  loads := self loads + 1.
  ^ PBAtomEnvelope tag: aTag oid: (ByteArray new: 16) state: (PBFrozenDict withAssociations: #()).
CountingStorage >> loadAt: aPointer expecting: aTag within: aChain
  ^ self loadAt: aPointer expecting: aTag.
"A host subclass of a handle: PBMutableObject is a value class (Task 13c fix round 3), so it is a valueSubclass:."
PBMutableObject valueSubclass: #SpecialHandle.

| c u v kinds storage pointer stub token e copy space base db a b t mk caught |
c := Check new.
PBTypeRegistry register: CountedAtom.
mk := [:kind :root :key :index | PBUnit kind: kind root: root key: key index: index].

"test_units_are_frozen_values"
u := mk value: #indexGroup value: 'd' value: 3 value: 'by_x'.
c that: 'rc6 test_units_are_frozen_values' is: { u = (mk value: #indexGroup value: 'd' value: 3 value: 'by_x').
    u hash = (mk value: #indexGroup value: 'd' value: 3 value: 'by_x') hash } equals: { true. true }.
c that: 'an initialised unit cannot be set again' signals: PBUserError during: [
  u _setKind: #key root: 'd' key: 4 index: nil].
kinds := PBUnit kinds collect: [:k | (mk value: k value: nil value: nil value: nil) kindName].
c that: 'the fourteen kinds are rc6 UnitKind''s' is: kinds asArray equals: #('root' 'root_presence' 'root_names' 'cell'
  'cell_names' 'key' 'element' 'count' 'records' 'position' 'whole' 'index_defs' 'index_group' 'range').
c that: 'an unknown kind is refused' signals: PBValidationError containing: 'kind' during: [mk value: #cells value: nil value: 'c' value: nil].
c that: 'a root is a String or nil' signals: PBValidationError during: [mk value: #root value: 3 value: nil value: nil].
c that: 'an index is a String or nil' signals: PBValidationError during: [mk value: #indexGroup value: 'd' value: 1 value: 7].
c that: 'units differ by kind, root, key and index' is: {
    u = (mk value: #key value: 'd' value: 3 value: 'by_x').
    u = (mk value: #indexGroup value: 'e' value: 3 value: 'by_x').
    u = (mk value: #indexGroup value: 'd' value: 4 value: 'by_x').
    u = (mk value: #indexGroup value: 'd' value: 3 value: 'by_y').
    u = (mk value: #indexGroup value: 'd' value: 3 value: nil) }
  equals: { false. false. false. false. false }.
c that: 'a unit is not equal to another object' is: (u = 3) equals: false.
c that: 'the fine kinds are rc6 _FINE_KINDS' is: (PBUnit kinds select: [:k | (mk value: k value: 'd' value: nil value: nil) isFine]) asArray
  equals: #(#key #element #count #records #position #indexGroup).

"10 and 10.0: one key of two forms (rc6 test_precondition_dictionary.py:313), so one unit; the
 expected token tells the forms apart (R6). true and 1 are two keys of a Dictionary, so two units
 (rc6 ExactKey)."
c that: '10 and 10.0 are one unit, of two forms' is: { (mk value: #key value: 'd' value: 10 value: nil) = (mk value: #key value: 'd' value: 10.0 value: nil).
    (mk value: #key value: 'd' value: 10 value: nil) hash = (mk value: #key value: 'd' value: 10.0 value: nil) hash }
  equals: { true. true }.
c that: 'whose tokens differ (R6)' is: (PBTokens same: (PBTokens of: 10) as: (PBTokens of: 10.0)) equals: false.
c that: 'a unit keeps the form it was made with' is: { (mk value: #element value: 's' value: 10.0 value: nil) key class. (mk value: #element value: 's' value: 10 value: nil) key class }
  equals: { Float. SmallInteger }.
c that: 'true and 1 are two units' is: ((mk value: #key value: 'd' value: true value: nil) = (mk value: #key value: 'd' value: 1 value: nil)) equals: false.
c that: 'Decimal 1.00 and 1 are one unit' is: ((mk value: #key value: 'd' value: (Decimal fromString: '1.00') value: nil) = (mk value: #key value: 'd' value: 1 value: nil)) equals: true.
c that: 'a value outside the format is no key' signals: PBValidationError during: [mk value: #key value: 'd' value: Object new value: nil].
c that: 'an unorderable key is identified by its exact token' is: { (mk value: #key value: 'd' value: (PBCodec canonical: #(1 2)) value: nil) = (mk value: #key value: 'd' value: (PBCodec canonical: #(1 2)) value: nil).
    (mk value: #key value: 'd' value: (PBCodec canonical: #(1 2)) value: nil) = (mk value: #key value: 'd' value: (PBCodec canonical: #(1 2.0)) value: nil) }
  equals: { true. false }.
c that: 'units are Dictionary keys' is: ((Dictionary new at: (mk value: #key value: 'd' value: 10 value: nil) put: 'x'; yourself)
  at: (mk value: #key value: 'd' value: 10.0 value: nil) ifAbsent: [nil]) equals: 'x'.

"asDictionary: rc6's _unit notation (pre-flight F26)."
c that: 'a unit''s asDictionary is rc6''s {kind, root, key, index}' is: (mk value: #indexGroup value: 'd' value: 5 value: 'e') asDictionary
  equals: (Dictionary new at: 'kind' put: 'index_group'; at: 'root' put: 'd'; at: 'key' put: 5; at: 'index' put: 'e'; yourself).
c that: 'a cell unit: root nil, key the cell name' is: (mk value: #cell value: nil value: 'm' value: nil) asDictionary
  equals: (Dictionary new at: 'kind' put: 'cell'; at: 'root' put: nil; at: 'key' put: 'm'; yourself).
c that: 'the cell unit has a root entry, nil' is: ((mk value: #cell value: nil value: 'm' value: nil) asDictionary includesKey: 'root') equals: true.
v := PBKeyRange root: 'd' index: 'r' low: (PBKeys orderKey: 1) high: nil lowInclusive: true highInclusive: false.
c that: 'a #range unit''s asDictionary has no key' is: (mk value: #range value: 'd' value: v value: 'r') asDictionary
  equals: (Dictionary new at: 'kind' put: 'range'; at: 'root' put: 'd'; at: 'index' put: 'r'; yourself).
c that: 'a unit with a nil index has no index' is: (mk value: #whole value: 'd' value: nil value: nil) asDictionary
  equals: (Dictionary new at: 'kind' put: 'whole'; at: 'root' put: 'd'; at: 'key' put: nil; yourself).
c that: 'a #whole unit''s key entry is there, nil' is: ((mk value: #whole value: 'd' value: nil value: nil) asDictionary includesKey: 'key') equals: true.
c that: 'a range unit is its range' is: (mk value: #range value: 'd' value: v value: 'r') = (mk value: #range value: 'd'
  value: (PBKeyRange root: 'd' index: 'r' low: (PBKeys orderKey: 1) high: nil lowInclusive: true highInclusive: false) value: 'r') equals: true.

"PBKeyRange: order keys, nil unbounded (rc6 _in_range)."
c that: 'a range holds its bounds as given' is: { v root. v index. v low. v high. v lowInclusive. v highInclusive }
  equals: { 'd'. 'r'. PBKeys orderKey: 1. nil. true. false }.
c that: 'includesOrderKey: by order key' is: (#(0 1 2 1000) collect: [:k | v includesOrderKey: (PBKeys orderKey: k)]) asArray
  equals: #(false true true true).
v := PBKeyRange root: 'd' index: nil low: (PBKeys orderKey: 1) high: (PBKeys orderKey: 5) lowInclusive: false highInclusive: false.
c that: 'exclusive bounds' is: ({ 1. 1.5. 5. 4.999 } collect: [:k | v includesOrderKey: (PBKeys orderKey: k)]) asArray
  equals: #(false true false true).
v := PBKeyRange root: 'd' index: nil low: nil high: (PBKeys orderKey: 'm') lowInclusive: false highInclusive: true.
c that: 'an open low bound, an inclusive high one' is: ({ 'a'. 'm'. 'n'. 3 } collect: [:k | v includesOrderKey: (PBKeys orderKey: k)]) asArray
  equals: #(true true false true).
c that: 'ranges are values' is: { v = (PBKeyRange root: 'd' index: nil low: nil high: (PBKeys orderKey: 'm') lowInclusive: false highInclusive: true).
    v hash = (PBKeyRange root: 'd' index: nil low: nil high: (PBKeys orderKey: 'm') lowInclusive: false highInclusive: true) hash.
    v = (PBKeyRange root: 'd' index: nil low: nil high: (PBKeys orderKey: 'm') lowInclusive: false highInclusive: false) }
  equals: { true. true. false }.
c that: 'a bound is an order key or nil' signals: PBValidationError during: [
  PBKeyRange root: 'd' index: nil low: 1 high: nil lowInclusive: true highInclusive: true].
c that: 'inclusiveness is a Boolean' signals: PBValidationError during: [
  PBKeyRange root: 'd' index: nil low: nil high: nil lowInclusive: nil highInclusive: true].

"Tokens (R6, R7)."
storage := CountingStorage new.
pointer := PBAtomPointer segment: (ByteArray withAll: (1 to: 16) asArray) offset: 40.
stub := CountedAtom unloadedAt: pointer storage: storage.
c that: 'an atom''s token is its pointer' is: (PBTokens of: stub) equals: pointer.
token := PBTokens of: (PBTuple withAll: { 1. stub }).
c that: 'a value holding an atom: its exact token and the pointer' is: token
  equals: (PBTuple withAll: { PBKeys exactToken: (PBTuple withAll: { 1. stub }). PBTuple withAll: { pointer } }).
c that: 'an atom''s token is its pointer, never loaded' is: { storage loads. stub isLoaded } equals: { 0. false }.
c that: 'a plain value''s token is its exact token' is: (PBTokens of: 'abc') equals: (PBKeys exactToken: 'abc').
c that: 'the absent value''s token' is: (PBTokens of: PBTokens missing) == PBTokens absent equals: true.
c that: 'the absent value is the transaction''s missing mark' is: PBTokens missing == PBTxState missing equals: true.
c that: 'Decimal 1 and 1.00 differ' is: (PBTokens same: (PBTokens of: (Decimal fromString: '1')) as: (PBTokens of: (Decimal fromString: '1.00'))) equals: false.
c that: 'ABA by value: equal values made twice have one token (R7)' is: (PBTokens same: (PBTokens of: (PBTuple withAll: #(1 'a'))) as: (PBTokens of: (PBTuple withAll: #(1 'a')))) equals: true.
c that: 'absent is the same only as absent' is: { PBTokens same: PBTokens absent as: PBTokens absent.
    PBTokens same: PBTokens absent as: (PBTokens of: nil). PBTokens same: (PBTokens of: nil) as: PBTokens absent }
  equals: { true. false. false }.

"test_exact_token_of_a_handle_subclass_is_its_canonical_encoding (D58): a token is a function of the
 canonical bytes, never of the class."
c that: 'rc6 test_exact_token_of_a_handle_subclass_is_its_canonical_encoding'
  is: { PBKeys exactToken: (SpecialHandle name: 'n'). PBKeys exactToken: (PBMutableObject name: 'n') }
  equals: { Check bytes: '81a4406d7574a16e'. Check bytes: '81a4406d7574a16e' }.
c that: 'and so is its token' is: (PBTokens of: (SpecialHandle name: 'n')) equals: (Check bytes: '81a4406d7574a16e').
c that: 'the subclass instance equals the handle' is: (SpecialHandle name: 'n') = (PBMutableObject name: 'n') equals: true.
c that: 'and is values_equal to it (one order key)' is: (PBKeys orderKey: (SpecialHandle name: 'n')) = (PBKeys orderKey: (PBMutableObject name: 'n')) equals: true.

"The conflict error (R36, P4-6)."
u := mk value: #cell value: nil value: 'c' value: nil.
e := PBConflictError text: 'x' unit: u database: 'db'.
copy := e copy.
c that: 'rc6 test_conflict_error_unit_survives_copy' is: { copy unit = e unit. copy database } equals: { true. 'db' }.
c that: 'the conflict keeps its text' is: { e messageText. e unit. e permitHeld. e cause } equals: { 'x'. u. false. nil }.
e := PBConflictError new messageText: 'boom'; yourself.
c that: 'rc6 test_conflict_error_keeps_its_existing_interface' is: { e unit. e database. e code. e messageText }
  equals: { nil. nil. 70100. 'boom' }.
e := PBConflictError held: 'boom'.
c that: 'a copy keeps the permit flag and the message' is: { e copy permitHeld. e copy messageText } equals: { true. 'boom' }.
c that: 'an explicit code' is: (PBConflictError new code: 5; yourself) code equals: 5.
c that: 'a unit is a PBUnit or nil' signals: PBValidationError during: [PBConflictError text: 'x' unit: 'c' database: 'db'].
c that: 'a database is a String or nil' signals: PBValidationError during: [PBConflictError text: 'x' unit: nil database: 3].
c that: 'rc6 test_conflict_error_is_a_locking_error' is: (PBConflictError inheritsFrom: PBLockingError) equals: true.

"test_errors.py (rc6 DEFAULTS; the classes protoBaseST has: errors.st names the three it has not,
 ProtoConstraintError, ProtoNotAuthorizedError and ProtoWriteRefusedError)."
c that: 'rc6 test_default_codes (9 of its 12 classes; ProtoConstraintError, ProtoNotAuthorizedError and ProtoWriteRefusedError have no counterpart)' is: ({ PBValidationError. PBUserError. PBCorruptionError. PBNotSupportedError. PBUnexpectedError.
    PBOutcomeUnknownError. PBLockingError. PBConflictError. PBTimeoutError } collect: [:cls | | err |
      err := cls new messageText: 'boom'; yourself.
      { err code. cls inheritsFrom: PBDBError. err messageText includesSubstring: 'boom' }]) asArray
  equals: ({ 10000. 20000. 30000. 40000. 60000. 60100. 70000. 70100. 70200 } collect: [:code | { code. true. true }]) asArray.
c that: 'rc6 test_explicit_code_wins_including_zero' is: ({ PBValidationError. PBUserError. PBCorruptionError. PBNotSupportedError.
    PBUnexpectedError. PBOutcomeUnknownError. PBLockingError. PBConflictError. PBTimeoutError } collect: [:cls |
      { (cls new messageText: 'x'; code: 0; yourself) code. (cls new messageText: 'x'; code: 7; yourself) code }]) asArray
  equals: ((1 to: 9) asArray collect: [:i | #(0 7)]).

"The conflicts of a commit name their unit and database: an object root read and changed is its #root
 unit, a cell read and changed its #cell unit (rc6 get_root_object_conflicts_with_change,
 get_mutable_conflicts_with_change). The space is made in the test's own directory under the system's
 temporary directory."
base := FileSystem temp / ('pbst-precondition-units-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
space := PBObjectSpace storage: (PBFileStorage path: base pathString).
db := space newDatabase: 'db'.
db newTransactionDo: [:tx | tx setRootObject: 'x' value: 1. tx newMutable: 'm' value: 1].
a := db newTransaction.
a getRootObject: 'x'.
a setRootObject: 'y' value: 1.
db newTransactionDo: [:tx | tx setRootObject: 'x' value: 2].
caught := [a commit. nil] on: PBConflictError do: [:err | err return: err].
c that: 'a read root changed: the conflict names #root x of db'
  is: (caught isNil ifTrue: [nil] ifFalse: [{ caught unit. caught database }])
  equals: { mk value: #root value: 'x' value: nil value: nil. 'db' }.
a := db newTransaction.
a getMutable: 'm'.
a setRootObject: 'y' value: 2.
db newTransactionDo: [:tx | tx setMutable: 'm' value: 2].
caught := [a commit. nil] on: PBConflictError do: [:err | err return: err].
c that: 'a read cell changed: the conflict names #cell m of db'
  is: (caught isNil ifTrue: [nil] ifFalse: [{ caught unit. caught database }])
  equals: { mk value: #cell value: nil value: 'm' value: nil. 'db' }.
"R7, ABA by value: x goes 2 -> 3 -> 2 while A has read it; A's commit holds."
a := db newTransaction.
a getRootObject: 'x'.
a setRootObject: 'y' value: 3.
db newTransactionDo: [:tx | tx setRootObject: 'x' value: 3].
db newTransactionDo: [:tx | tx setRootObject: 'x' value: 2].
c that: 'ABA by value: a value changed and restored still holds' is: ([a commit. true] on: PBConflictError do: [:err | err return: err messageText])
  equals: true.
space close.
c report displayNl
] ensure: [base deleteAll].
