"EXPECT: ok 13"
"Positional access on a keyed tree (phase 4, Task 7; proto_db v2.0.0rc6
 proto_db/collections/dictionaries.py key_at_position :222-234 and position_of :236-250; rc6 spec
 R17 and A-4; decisions P4-8 and P4-27; pre-flight F17).

 - PBDictionary >> keyAtPosition: i answers the key at the 0-based position i in key order, by the
   node counts; a negative i counts from the end; a position out of range is PBValidationError with
   rc6's text, and so is a position that is not an Integer (a Boolean included).
 - PBDictionary >> positionOf: aKey answers the 0-based position of aKey, by the node counts; a key
   is found by its order key (1 and 1.0 are one key); an absent key is PBValidationError with A-4's
   text (rc6: 'The key {key!r} is not in the {type(self).__name__}').
 - Only PBDictionary has them, as rc6's Dictionary: a hash order has no reference (pre-flight F17).
 The recording of these reads (the whole collection) is Task 9's."
Import from: 'protobase'.
Import from: '_check'.
| c d e keys |
c := Check new.
d := PBDictionary new.
#(50 10 40 20 30) do: [:k | d := d setAt: k value: k * 2].
d := d setAt: 'z' value: 'last'.
keys := (0 to: 5) collect: [:i | d keyAtPosition: i].
c that: 'keyAtPosition: is 0-based, in key order' is: keys asArray equals: #(10 20 30 40 50 'z').
c that: 'a negative position counts from the end' is: { d keyAtPosition: -1. d keyAtPosition: -6 } equals: { 'z'. 10 }.
c that: 'a position past the end is out of range, with rc6''s text' signals: PBValidationError
  containing: 'Dictionary position 6 out of range for a dictionary of 6' during: [d keyAtPosition: 6].
c that: 'a negative position before the start is out of range, with rc6''s text' signals: PBValidationError
  containing: 'Dictionary position -7 out of range for a dictionary of 6' during: [d keyAtPosition: -7].
c that: 'an empty dictionary has no position 0' signals: PBValidationError
  containing: 'Dictionary position 0 out of range for a dictionary of 0' during: [PBDictionary new keyAtPosition: 0].
c that: 'a position that is not an Integer is refused' signals: PBValidationError
  containing: 'A Dictionary position must be an Integer' during: [d keyAtPosition: 1.0].
c that: 'a Boolean is not a position' signals: PBValidationError
  containing: 'A Dictionary position must be an Integer' during: [d keyAtPosition: true].
c that: 'positionOf: is 0-based, in key order' is: (#(10 20 30 40 50 'z') collect: [:k | d positionOf: k]) asArray
  equals: #(0 1 2 3 4 5).
c that: 'positionOf: finds a key by its order key (1 and 1.0 are one key)' is: (d positionOf: 30.0) equals: 2.
c that: 'positionOf: of an absent key is refused with A-4''s text' signals: PBValidationError
  containing: 'The key 35 is not in the PBDictionary' during: [d positionOf: 35].
c that: 'positionOf: names an absent String key by its repr' signals: PBValidationError
  containing: 'The key ''y'' is not in the PBDictionary' during: [d positionOf: 'y'].
e := PBHashDictionary new setAt: 1 value: 1.
c that: 'PBHashDictionary does not understand keyAtPosition:' is: (e respondsTo: #keyAtPosition:) equals: false.
c that: 'PBHashDictionary does not understand positionOf:' is: (e respondsTo: #positionOf:) equals: false.
c report displayNl.
