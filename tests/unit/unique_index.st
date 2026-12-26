"EXPECT: ok 26"
"Unique equality indexes (phase 4, Task 13; proto_db v2.0.0rc6 spec R29, B6, section 12 item 7; ported from
 tests/unit/test_unique_index.py, with the brief's cases).

 PBEqualityIndex name:keySpec:unique: true refuses a second element under one key: against the
 transaction's own view at the write (PBValidationError), against a concurrent commit at commit
 (PBConflictError on the #indexGroup unit of the key, found on the reapplied state), the retry then seeing
 the duplicate. PBMissing and nil never count; 1 and 1.0 are one key; an unorderable key is refused;
 replacing a Dictionary entry by a value with the same key is not a duplicate; only the final reapplied
 state counts. unique is persisted in the index state only when true, after member_tokens (rc6 sets it
 after the key-group fields); an index without it reads as not unique.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function, in the standalone mode."
Import from: 'protobase'.
Import from: '_check'.

| c base n dir newSpace space db unique seed content a b e attempts outcome plain d other state notUnique |
c := Check new.
base := FileSystem temp / ('pbst-unique-index-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
n := Atom on: 0.
newSpace := [| i | n swap: [:old | i := old + 1. i].
  dir := base / ('s' , i printString).
  PBObjectSpace storage: (PBFileStorage path: dir pathString)].
unique := [:name | PBEqualityIndex name: name keySpec: PBKeySpec element unique: true].
"seed: the root d, a Dictionary of the pairs with the unique index u on the element."
seed := [:aDb :pairs | aDb newTransactionDo: [:x | | dict |
  dict := x newDictionary.
  pairs do: [:p | dict := dict setAt: p key value: p value].
  x setRootObject: 'd' value: (dict addIndex: (unique value: 'u'))]].
content := [:aDb | aDb newTransactionDo: [:x | | out |
  out := OrderedCollection new.
  (x getRootObject: 'd') keysAndValuesDo: [:k :v | out add: k -> v].
  (out asArray sort: [:p :q | p key <= q key])]].

"test_unique_concurrent_same_value_one_commits (the brief: two transactions insert different keys with one
 indexed value: one commits)"
space := newSpace value. db := space newDatabase: 'db'.
seed value: db value: { 'a' -> 1 }.
a := db newTransaction. b := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'x' value: 5).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'y' value: 5).
b commit.
e := [a commit. nil] on: PBConflictError do: [:err | err return: err].
c that: 'rc6 test_unique_concurrent_same_value_one_commits: the second conflicts on the group of 5'
  is: (e isNil ifTrue: [nil] ifFalse: [e unit]) equals: (PBUnit kind: #indexGroup root: 'd' key: 5 index: 'u').
c that: 'the conflict text is rc6''s'
  is: (e isNil ifTrue: [nil] ifFalse: [e messageText])
  equals: 'Root ''d'' of database ''db'' cannot take this transaction''s changes: a concurrent commit added an element with the key 5 to the unique index ''u'' (unit INDEX_GROUP)'.
c that: 'rc6 test_unique_concurrent_same_value_one_commits: the content' is: (content value: db) equals: { 'a' -> 1. 'y' -> 5 }.
space close.

"test_unique_violation_own_view_is_validation_error"
space := newSpace value. db := space newDatabase: 'db'.
seed value: db value: { 'a' -> 5 }.
outcome := db newTransactionDo: [:x | | dict r |
  dict := x getRootObject: 'd'.
  r := { [dict setAt: 'b' value: 5. nil] on: PBValidationError do: [:err | err return: err messageText].
    [(dict setAt: 'b' value: 6) setAt: 'c' value: 6. nil] on: PBValidationError do: [:err | err return: err messageText] }.
  x setRootObject: 'd' value: (dict setAt: 'b' value: 7).
  r].
c that: 'rc6 test_unique_violation_own_view_is_validation_error: a duplicate in the own view'
  is: outcome first equals: 'Index ''u'' (EqualityIndex on <element>) is unique and already holds an element with the key 5'.
c that: 'rc6 test_unique_violation_own_view_is_validation_error: a duplicate of the own write'
  is: (outcome last notNil and: [outcome last includesSubstring: 'unique']) equals: true.
c that: 'rc6 test_unique_violation_own_view_is_validation_error: the content' is: (content value: db) equals: { 'a' -> 5. 'b' -> 7 }.
c that: 'rc6 test_unique_violation_own_view_is_validation_error: building over duplicates is refused'
  signals: PBValidationError containing: 'unique'
  during: [((PBDictionary new setAt: 'a' value: 1) setAt: 'b' value: 1) addIndex: (unique value: 'v')].
space close.

"test_unique_retry_sees_duplicate_validation_error (the brief: the retry fails with PBValidationError)"
space := newSpace value. db := space newDatabase: 'db'.
seed value: db value: { 'a' -> 1 }.
attempts := Atom on: 0.
outcome := [db run: [:x | | dict k |
    attempts swap: [:old | k := old + 1. k].
    dict := (x getRootObject: 'd') setAt: 'x' value: 5.
    k = 1 ifTrue: [db newTransactionDo: [:y | y setRootObject: 'd' value: ((y getRootObject: 'd') setAt: 'y' value: 5)]].
    x setRootObject: 'd' value: dict].
  nil] on: Error do: [:err | err return: err class].
c that: 'rc6 test_unique_retry_sees_duplicate_validation_error: the retry fails with PBValidationError'
  is: { outcome. attempts value } equals: { PBValidationError. 2 }.
c that: 'rc6 test_unique_retry_sees_duplicate_validation_error: the content' is: (content value: db) equals: { 'a' -> 1. 'y' -> 5 }.
space close.

"test_unique_missing_and_none_allowed"
space := newSpace value. db := space newDatabase: 'db'.
db newTransactionDo: [:x | | dict |
  dict := x newDictionary addIndex: (PBEqualityIndex name: 'by_email' keySpec: (PBKeySpec path: 'email') unique: true).
  dict := (dict setAt: 'a' value: (x newObject: { 'name' -> 'a' })) setAt: 'b' value: (x newObject: { 'name' -> 'b' }).
  dict := (dict setAt: 'c' value: (x newObject: { 'email' -> nil })) setAt: 'e' value: (x newObject: { 'email' -> nil }).
  dict := dict setAt: 'f' value: (x newObject: { 'email' -> 'f@x' }).
  x setRootObject: 'd' value: dict].
a := db newTransaction. b := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'g' value: (a newObject: { 'email' -> nil })).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'h' value: (b newObject: { 'email' -> nil })).
b commit.
c that: 'rc6 test_unique_missing_and_none_allowed: nil keys of two transactions compose'
  is: ([a commit. nil] on: Error do: [:err | err return: err messageText]) equals: nil.
outcome := db newTransactionDo: [:x | | dict |
  dict := x getRootObject: 'd'.
  { dict size. [(dict getIndex: 'by_email') validate: dict elements. true] on: Error do: [:err | err return: err messageText].
    [dict setAt: 'z' value: (x newObject: { 'email' -> 'f@x' }). nil] on: PBValidationError do: [:err | err return: #refused] }].
c that: 'rc6 test_unique_missing_and_none_allowed' is: outcome equals: #(7 true #refused).
space close.

"test_unique_int_float_duplicate"
space := newSpace value. db := space newDatabase: 'db'.
seed value: db value: { 'a' -> 1 }.
c that: 'rc6 test_unique_int_float_duplicate: 1.0 duplicates 1 in the own view'
  is: (db newTransactionDo: [:x | [(x getRootObject: 'd') setAt: 'b' value: 1.0. nil] on: PBValidationError do: [:err |
    err return: ((err messageText includesSubstring: 'unique') ifTrue: [#refused] ifFalse: [err messageText])]])
  equals: #refused.
a := db newTransaction. b := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'x' value: 2).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'y' value: 2.0).
b commit.
e := [a commit. nil] on: PBConflictError do: [:err | err return: err].
c that: 'rc6 test_unique_int_float_duplicate: 2 and 2.0 conflict on the group of index u'
  is: (e isNil ifTrue: [nil] ifFalse: [{ e unit kind. e unit index }]) equals: #(#indexGroup 'u').
space close.

"test_unique_unorderable_key_refused"
space := newSpace value. db := space newDatabase: 'db'.
seed value: db value: { 'a' -> 1 }.
{ 'list' -> (PBFrozenList withAll: #(1 2)). 'dict' -> (PBFrozenDict withAssociations: { 'k' -> 1 }). 'nan' -> Float nan } do: [:pair |
  outcome := db newTransactionDo: [:x |
    { [(x getRootObject: 'd') setAt: 'b' value: pair value. nil] on: PBValidationError do: [:err | err return: err messageText].
      [(x newDictionary setAt: 'b' value: pair value) addIndex: (unique value: 'v'). nil]
        on: PBValidationError do: [:err | err return: err messageText] }].
  c that: 'rc6 test_unique_unorderable_key_refused[' , pair key , ']'
    is: (outcome collect: [:t | t notNil and: [(t includesSubstring: 'is unique and cannot hold the key')
      and: [t includesSubstring: 'a key of a unique index must have an order (a list, a dict or NaN has none)']]])
    equals: #(true true)].
space close.

"test_unique_replace_same_dictionary_key_allowed"
space := newSpace value. db := space newDatabase: 'db'.
seed value: db value: { 'a' -> 5. 'b' -> 6 }.
db newTransactionDo: [:x | x setRootObject: 'd' value: (((x getRootObject: 'd') setAt: 'a' value: 5) setAt: 'a' value: 5.0)].
c that: 'rc6 test_unique_replace_same_dictionary_key_allowed: the entry replaced in place'
  is: ((content value: db) collect: [:p | { p key. p value. p value class == Float }])
  equals: #(#('a' 5.0 true) #('b' 6 false)).
a := db newTransaction. b := db newTransaction.
a setRootObject: 'd' value: ((a getRootObject: 'd') setAt: 'a' value: 5).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'c' value: 7).
b commit.
c that: 'rc6 test_unique_replace_same_dictionary_key_allowed: reapplied over a concurrent commit'
  is: ([a commit. (content value: db) collect: [:p | { p key. p value. p value class == Float }]]
    on: Error do: [:err | err return: err messageText])
  equals: #(#('a' 5 false) #('b' 6 false) #('c' 7 false)).
space close.

"test_unique_checked_on_the_final_reapplied_state"
space := newSpace value. db := space newDatabase: 'db'.
seed value: db value: { 'a' -> 5 }.
a := db newTransaction. b := db newTransaction.
a setRootObject: 'd' value: ((((a getRootObject: 'd') removeAt: 'a') setAt: 'b' value: 5) setAt: 'a' value: 6).
b setRootObject: 'd' value: ((b getRootObject: 'd') setAt: 'c' value: 7).
b commit.
c that: 'rc6 test_unique_checked_on_the_final_reapplied_state: A commits'
  is: ([a commit. content value: db] on: Error do: [:err | err return: err messageText])
  equals: { 'a' -> 6. 'b' -> 5. 'c' -> 7 }.
c that: 'rc6 test_unique_checked_on_the_final_reapplied_state: the index agrees with the content'
  is: (db newTransactionDo: [:x | | dict | dict := x getRootObject: 'd'.
    [(dict getIndex: 'u') validate: dict elements. true] on: Error do: [:err | err return: err messageText]])
  equals: true.
space close.

"test_unique_attribute_persisted_and_old_index_reads_false"
plain := PBEqualityIndex name: 'p' keySpec: PBKeySpec element.
c that: 'rc6 test_unique_attribute_persisted_and_old_index_reads_false: a plain index is not unique, holds no unique field'
  is: { plain isUnique. plain _state includesKey: 'unique' } equals: #(false false).
c that: 'rc6 test_unique_attribute_persisted_and_old_index_reads_false: a unique index holds unique true, after member_tokens'
  is: { (unique value: 'u') isUnique. (unique value: 'u') _state keys asArray }
  equals: #(true #('name' 'key_spec' 'groups' 'side' 'total_count' 'member_tokens' 'unique')).
c that: 'rc6 test_unique_attribute_persisted_and_old_index_reads_false: the definition data names unique false'
  is: ((plain _definitionData at: 2) asArray detect: [:f | (f at: 1) = 'unique'] ifNone: [nil]) equals: (PBTuple withAll: { 'unique'. false }).
c that: 'rc6 test_unique_attribute_persisted_and_old_index_reads_false: unique must be a Boolean'
  signals: PBValidationError containing: 'PBEqualityIndex unique must be a Boolean, not 1'
  during: [PBEqualityIndex name: 'x' keySpec: PBKeySpec element unique: 1].
space := newSpace value. db := space newDatabase: 'db'.
db newTransactionDo: [:x | x setRootObject: 'd' value: (((x newDictionary setAt: 'a' value: 1) addIndex: (unique value: 'u')) addIndex: plain)].
space close.
"A fresh space over the same directory decodes both indexes from their records."
other := PBObjectSpace storage: (PBFileStorage path: dir pathString).
outcome := (other openDatabase: 'db') newTransactionDo: [:x | | dict u p |
  dict := x getRootObject: 'd'.
  u := dict getIndex: 'u'. p := dict getIndex: 'p'.
  state := { u isUnique. u explain at: 'unique' ifAbsent: [nil]. p isUnique. p explain includesKey: 'unique'.
    p empty isUnique. u empty isUnique.
    [dict setAt: 'b' value: 1. nil] on: PBValidationError do: [:err | err return: #refused] }.
  x setRootObject: 'd' value: (dict setAt: 'b' value: 2).
  state].
c that: 'rc6 test_unique_attribute_persisted_and_old_index_reads_false: both indexes decoded from their records'
  is: outcome equals: #(true true false false false true #refused).
other close.

"An index whose persisted unique is not true (rc6 _is_unique: unique is True) is not unique."
notUnique := PBEqualityIndex _unsavedWithState: (PBFrozenDict withAssociations:
  ((PBEqualityIndex name: 'q' keySpec: PBKeySpec element) _state associations asArray , { 'unique' -> 1 })).
c that: 'a persisted unique of 1 reads as not unique' is: notUnique isUnique equals: false.
c report
] ensure: [base deleteAll].
