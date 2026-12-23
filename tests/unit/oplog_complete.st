"EXPECT: ok 16"
"Collection versions keep no operation log (phase 4, Task 8; rewritten in place from the operation logs
 of plan Task 16, decision P4-17; rc6 spec section 9, 'What is retired', and R11; decision P4-22). The
 opLog, logComplete, isMergeable, consumed and rebaseOnto: of rc4's ConcurrentOptimized collections are
 retired with the blind-write merge they served: a collection written to a root replaces it, compared
 against the base, and concurrent writers of one collection compose through linked copies (Task 9).
 What the log carried that stays: every mutator call answers a new version and leaves its receiver
 unchanged, a blind call (one that changes nothing) included, with the same tree; a refused key changes
 nothing; a loaded version derives versions as one built in memory does; a PBDictionary holds a large
 value in its stored form, the PBValueBox, and a derived version shares that box (ProtoBase D51: the
 value is not written twice)."
Import from: 'protobase'.
Import from: '_check'.

| c d d1 d2 blind sink twin big withBig box derived node base |
c := Check new.
d := PBDictionary new.
c that: 'a version has no operation log' signals: MessageNotUnderstood during: [d opLog].
c that: 'nor a log completeness' signals: MessageNotUnderstood during: [d logComplete].
c that: 'nor a mergeable mark' signals: MessageNotUnderstood during: [d isMergeable].
c that: 'nor a consumed cell' signals: MessageNotUnderstood during: [d consumed].
c that: 'nor a rebase' signals: MessageNotUnderstood during: [d rebaseOnto: PBDictionary new].
d1 := d setAt: 'a' value: 1.
d2 := d1 removeAt: 'a'.
c that: 'the parent is unchanged' is: d1 items equals: { 'a' -> 1 }.
c that: 'removeAt: answers the version without the key' is: d2 count equals: 0.
blind := d2 removeAt: 'a'.
c that: 'a blind write answers a new version' isTrue: blind ~~ d2.
c that: 'with the same tree' isTrue: (blind stateAt: 'root') == (d2 stateAt: 'root').
c that: 'a refused key changes nothing' signals: PBValidationError during: [d1 setAt: Float nan value: 1].

"Loaded versions."
base := FileSystem temp / ('pbst-oplog-complete-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
sink := PBFileStorage path: base pathString.
d1 _saveInto: sink.
twin := d1 _decodedTwin.
c that: 'a loaded version holds the content' is: twin items equals: { 'a' -> 1 }.
c that: 'a version derived from it holds both' is: (twin setAt: 'b' value: 2) items equals: { 'a' -> 1. 'b' -> 2 }.
c that: 'and leaves it unchanged' is: twin items equals: { 'a' -> 1 }.

"The stored form of a large value."
big := String new: PBAvl valueBoxMin withAll: $v.
withBig := PBDictionary new setAt: 'big' value: big.
box := (withBig stateAt: 'root') storedValue.
c that: 'a large value is stored boxed' is: box class equals: PBValueBox.
derived := withBig setAt: 'other' value: 1.
node := PBAvl keyAt: (derived stateAt: 'root') key: 'big'.
c that: 'a derived version shares the box' isTrue: node storedValue == box.
c that: 'and reads the value' is: (derived getAt: 'big') equals: big.
sink close.
c report displayNl.
