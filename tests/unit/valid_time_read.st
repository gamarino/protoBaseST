"EXPECT: ok 17"
"Valid time read at a session date, lineages and the session date itself (plan phase 3, Task 13; proto_db decisions
 D108, D109, D111; protoBaseST decisions P3-21 and P3-22).

 No rc6 test navigates a many end at a date, so the answers compared here are rc6's on two spaces rc6 writes into a
 mktemp -d directory, recorded by ../interop/py_rc6_valid_time.py (never typed in):

 - the ERP database of the model track (examples/model/build_erp.py), whose gadget has two price agreements in one
   lineage, 38.00 from 2026-01-01 superseded from 2026-07-01 by 39.50: the gadget's agreements (an unordered end)
   navigated by a session without a date and by sessions opened at 2026-03-15, 2026-06-30, 2026-07-01 and 2026-09-01
   (validAt:): the members, their prices, size, includes: of each agreement, the stored collection's count (every
   period, at every date), and the refusal of a position (an unordered end has none); the lineage of each agreement
   (lineageOf:, compared in rc6's data form through PBSemanticJson), the refusal of the lineage of a product (no
   period), and the refusal of a session date that is not a date;
 - a space of the module acme_t13 (an ordered end whose members have periods; no rc6 module has one): the members at
   three dates and without one, their first position, and the position after the last. Decision P3-21: at: is
   1-based; past the last member rc6 refuses at a date with Python's IndexError, which has no counterpart, and
   protoBaseST refuses as P3-21 does, with the count of the members that hold.

 What validAt: answers is a new session, the receiver unchanged, sharing the verified model the receiver had verified
 (decision P3-22). SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_acmefixtures'.
Import from: '_rc6refusal'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.

| c tree made rec erpSpace ordSpace snap base reader gadget dateOf sessionAt members versions refusalOf json ordered
  holder terms |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  Smalltalk exit: 0].
json := (Import from: 'json') JSON.
tree := (OSProcess command: 'mktemp -d') trimSeparators.
erpSpace := nil.
ordSpace := nil.
"'YYYY-MM-DD' as a CalendarDate."
dateOf := [:aText | CalendarDate year: (aText copyFrom: 1 to: 4) asNumber month: (aText copyFrom: 6 to: 7) asNumber
  day: (aText copyFrom: 9 to: 10) asNumber].
"rc6's recorded refusal {error, text} as Rc6Refusal reads one."
refusalOf := [:aForm | Dictionary new at: 'class' put: (aForm at: 'error'); at: 'text' put: (aForm at: 'text'); yourself].
[made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && export PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 && "$PY_RC6" ../../examples/model/build_erp.py "$1" > /dev/null && "$PY_RC6" ../interop/py_rc6_valid_time.py "$1" "$2" "$3"'.
  'record'. tree , '/space'. tree , '/valid_time.json'. tree , '/ordered' }.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
c that: 'rc6 built the ERP database and recorded its answers at dates' is: made exitCode equals: 0.
rec := json parse: (FileReference path: tree , '/valid_time.json') contents.
"The recording is pinned by its count of values and the SHA-256 of its normal form (../interop/rc6_pin.py; findings
 L115 and C1 of the phase-final review), and holds the dates the checks below read."
c that: 'the valid-time recording is pinned: its values and the SHA-256 of its normal form (rc6_pin.py)'
  is: (OSProcess run: 'bash' arguments: { '-c'. 'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/rc6_pin.py "$1" "$2"'.
    'pin'. tree , '/valid_time.json'. '' }) output trimSeparators
  equals: 'values 125 sha256 a2acf80e14816da27abe77a6808fd58978e9383a6c77e77e3186c1eb27c4a8c8'.
c that: 'the recording reads the gadget''s agreements without a date and at the four dates'
  is: ((rec at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray
  equals: #('2026-03-15' '2026-06-30' '2026-07-01' '2026-09-01' 'none').
c that: 'the recording reads the ordered terms without a date and at the three dates'
  is: (((rec at: 'ordered') at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray
  equals: #('2026-01-01' '2026-03-15' '2026-09-01' 'none').

"--- the ERP database: the gadget's agreements at a date --------------------------------------------------------"

erpSpace := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
snap := (erpSpace openDatabase: 'erp') snapshotAt: (rec at: 'ref').
base := snap semanticSession.
reader := PBEntityReader on: base.
gadget := reader versionAt: (rec at: 'gadget').
sessionAt := [:aKey | aKey = 'none' ifTrue: [base] ifFalse: [base validAt: (dateOf value: aKey)]].
versions := (((rec at: 'gadget_agreements') values asSortedCollection: [:a :b | a <= b]) asArray)
  collect: [:cell | reader versionAt: cell].
c that: 'the gadget''s agreements without a date and at each date: the members, their prices, size, the stored count'
  is: (((rec at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | found |
      found := (PBEntityReader on: (sessionAt value: key)) navigate: 'agreements' from: gadget.
      { key. found asArray collect: [:v | v cell]. found asArray collect: [:v | (v attribute: 'price') printString].
        found size. found collection count. found ordered }])
  equals: (((rec at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | r |
      r := (rec at: 'members') at: key.
      { key. (r at: 'cells') asArray. (r at: 'prices') asArray. r at: 'size'. r at: 'collection_count'. r at: 'ordered' }]).
c that: 'the gadget''s agreements without a date and at each date: includes: of each agreement read without a date'
  is: (((rec at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | found |
      found := (PBEntityReader on: (sessionAt value: key)) navigate: 'agreements' from: gadget.
      versions collect: [:v | { v cell. found includes: v }]])
  equals: (((rec at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | r |
      r := ((rec at: 'members') at: key) at: 'includes'.
      versions collect: [:v | { v cell. r at: v cell }]]).
c that: 'an unordered end read at a date has no positions: at: 1 and the one past the last refuse as rc6 (Rc6Refusal)'
  is: (((rec at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | found r |
      found := (PBEntityReader on: (sessionAt value: key)) navigate: 'agreements' from: gadget.
      r := (rec at: 'members') at: key.
      { key.
        Rc6Refusal differenceOf: ([found at: 1. nil] on: PBDBError do: [:e | e return: e]) from: (refusalOf value: (r at: 'first')).
        Rc6Refusal differenceOf: ([found at: found size + 1. nil] on: PBDBError do: [:e | e return: e])
          from: (refusalOf value: (r at: 'past')) }])
  equals: (((rec at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key | { key. nil. nil }]).
members := (PBEntityReader on: (base validAt: (dateOf value: '2026-09-01'))) navigate: 'agreements' from: gadget.
c that: 'Task 5''s assumption: a session at 2026-09-01 navigates the gadget''s agreements to the one 39.50 agreement'
  is: { members size. members first cell. members includes: (reader versionAt: ((rec at: 'gadget_agreements') at: 'old')).
    members collection count }
  equals: { ((rec at: 'members') at: '2026-09-01') at: 'size'. (rec at: 'gadget_agreements') at: 'new'.
    (((rec at: 'members') at: '2026-09-01') at: 'includes') at: ((rec at: 'gadget_agreements') at: 'old').
    ((rec at: 'members') at: '2026-09-01') at: 'collection_count' }.

"--- lineages, and the session date ------------------------------------------------------------------------------"

c that: 'lineageOf: each agreement answers rc6''s members in rc6''s data form (PBSemanticJson)'
  is: (((rec at: 'lineage') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:cell |
      { cell. PBSemanticJson toJson: (base lineageOf: (PBMutableObject name: cell)) }])
  equals: (((rec at: 'lineage') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:cell |
      { cell. (rec at: 'lineage') at: cell }]).
c that: 'lineageOf: a version answers as of its cell; dates are CalendarDates, an open end nil, links handles'
  is: ((base lineageOf: (reader versionAt: ((rec at: 'gadget_agreements') at: 'new'))) collect: [:m |
      { (m at: 'start') class name. (m at: 'end') isNil. (m at: 'entity') class name.
        ((m at: 'predecessors') , (m at: 'successors')) allSatisfy: [:h | h isKindOf: PBMutableObject] }])
  equals: (((rec at: 'lineage') at: ((rec at: 'gadget_agreements') at: 'new')) collect: [:m |
      { #CalendarDate. (m at: 'end') isNil. #PBMutableObject. true }]) asArray.
c that: 'lineageOf: an entity without a period refuses with rc6''s class and text'
  is: (Rc6Refusal differenceOf: ([base lineageOf: (PBMutableObject name: (rec at: 'gadget')). nil]
      on: PBDBError do: [:e | e return: e]) from: (refusalOf value: (rec at: 'lineage_refusal')))
  equals: nil.
c that: 'rc6 test_a_session_date_is_a_date_or_a_datetime: validAt: of a String refuses as rc6 does, class and text'
  is: (Rc6Refusal differenceOf: ([base validAt: '2026-07-01'. nil] on: PBDBError do: [:e | e return: e])
      from: (refusalOf value: (rec at: 'session_refusal')))
  equals: nil.
c that: 'validAt: answers a new session at that date; the receiver is unchanged; nil reads without a date'
  is: { base validAt. (base validAt: (dateOf value: '2026-07-01')) validAt = (dateOf value: '2026-07-01').
    (base validAt: (dateOf value: '2026-07-01')) == base. base validAt. ((base validAt: (dateOf value: '2026-07-01'))
      validAt: nil) validAt. (base validAt: (dateOf value: '2026-07-01')) snapshot == base snapshot }
  equals: { nil. true. false. nil. nil. true }.
"P3-50 as amended by values phases 1-3, Task 8 (V-23, V-24): a session keeps the space's verified entry (its model and
 the schema its key shares), and, for the sessions no shared schema answers, its migration items and (fix wave F5)
 the migration values per type, kept for one model and one pending statement state (rc6 session._migrated); its own
 schema field is gone."
c that: 'P3-22: the dated session shares the verified model its receiver verified, no other cache but the space''s entry, P3-50''s items and F5''s'
  is: { base _verified == (base validAt: (dateOf value: '2026-07-01')) _verified.
    (base validAt: (dateOf value: '2026-07-01')) class allInstVarNames asArray }
  equals: { true. #('snapshot' 'verified' 'validAt' 'migrationItems' 'migrated') }.

"--- an ordered end whose members have periods (acme_t13) ---------------------------------------------------------"

ordered := rec at: 'ordered'.
ordSpace := PBObjectSpace storage: (PBFileStorage path: tree , '/ordered/space').
snap := (ordSpace openDatabase: 't13') snapshotAt: (ordered at: 'ref').
base := snap semanticSession.
holder := (PBEntityReader on: base) versionAt: (ordered at: 'holder').
terms := (((ordered at: 'terms') keys asSortedCollection: [:a :b | a <= b]) asArray)
  collect: [:n | (PBEntityReader on: base) versionAt: ((ordered at: 'terms') at: n)].
c that: 'an ordered end at each date: the members that hold, in stored order, size, at: 1 and includes:'
  is: (((ordered at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | found |
      found := (PBEntityReader on: (key = 'none' ifTrue: [base] ifFalse: [base validAt: (dateOf value: key)]))
        navigate: 'terms' from: holder.
      { key. found asArray collect: [:v | v cell]. found size. (found at: 1) cell.
        terms collect: [:v | found includes: v] }])
  equals: (((ordered at: 'members') keys asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | r |
      r := (ordered at: 'members') at: key.
      { key. (r at: 'cells') asArray. r at: 'size'. (r at: 'first') at: 'cell'.
        terms collect: [:v | (r at: 'includes') at: v cell] }]).
c that: 'P3-21 without a date: the position past the last refuses with rc6''s class and text, the position 1-based'
  is: [| found r |
      found := (PBEntityReader on: base) navigate: 'terms' from: holder.
      r := ((ordered at: 'members') at: 'none') at: 'past'.
      "rc6's index is 0-based: its members[size] is protoBaseST's at: size + 1, so its text names size."
      Rc6Refusal differenceOf: ([found at: found size + 1. nil] on: PBDBError do: [:e | e return: e])
        from: (refusalOf value: (Dictionary new at: 'error' put: (r at: 'error');
          at: 'text' put: ((r at: 'text') copyReplaceAll: 'position ' , found size printString
            with: 'position ' , (found size + 1) printString); yourself))] value
  equals: nil.
c that: 'P3-21 at a date: rc6 raises IndexError past the last; protoBaseST refuses as a list of the members that hold'
  is: ((((ordered at: 'members') keys reject: [:k | k = 'none']) asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | found r |
      found := (PBEntityReader on: (base validAt: (dateOf value: key))) navigate: 'terms' from: holder.
      r := ((ordered at: 'members') at: key) at: 'past'.
      { key. r at: 'error'. [found at: found size + 1. 'no error'] on: PBDBError do: [:e |
          e class name asString , ': ' , e messageText] }])
  equals: ((((ordered at: 'members') keys reject: [:k | k = 'none']) asSortedCollection: [:a :b | a <= b]) asArray collect: [:key |
      | size |
      size := ((ordered at: 'members') at: key) at: 'size'.
      { key. 'IndexError'. 'PBValidationError: List position ' , (size + 1) printString , ' out of range for a list of '
          , size printString }]).
c report displayNl]
  ensure: [
    erpSpace isNil ifFalse: [erpSpace close].
    ordSpace isNil ifFalse: [ordSpace close].
    (FileReference path: tree) deleteAll].
