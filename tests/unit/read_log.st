"EXPECT: ok 33"
"The read log of the precondition model (phase 4, Task 6; proto_db v2.0.0rc6 proto_db/preconditions.py
 ReadLog, ported from tests/unit/test_preconditions_core.py; rc6 spec R8, R9, R66, R67).

 PBReadLog is immutable: every record answers a new log and leaves the receiver unchanged. A transaction
 holds its log in its bookkeeping Atom and replaces it with swap:, so the log needs no lock of its own:
 rc6's thread-safe ReadLog (a lock around a dict) is here a value behind a compare-and-swap.
 - The first observation of a unit wins (R8, R9): a later record of the same unit adds nothing.
 - At most PBReadLog escalationLimit (1024) fine units (key, element, count, records, position, index
   group) and ranges per root; the next one replaces them all by the root's #whole unit, whose expected
   token is what the log's wholeToken block answers for the root (the base's whole token), nil without one
   (R66). Other roots and cells are kept.
 - A #whole record drops the root's fine units and ranges, and later fine records of it are covered.
 - A range is recorded once, in first-record order.
 - #absent (PBTokens absent) is an expected value of its own.
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.

"Records 200 cell units into the log the Atom holds, by swap:, from its own actor (rc6
 test_concurrent_records_lose_nothing's worker)."
Object subclass: #LogWriter.
LogWriter >> record: anAtom thread: t
  1 to: 200 do: [:i |
    anAtom swap: [:log | log record: (PBUnit kind: #cell root: nil key: t printString , '-' , i printString index: nil)
      expected: i]].
  ^ t.

| c key log u held whole pre r1 r2 limit before holder futures during dUnits |
c := Check new.
key := [:root :k | PBUnit kind: #key root: root key: k index: nil].
limit := PBReadLog escalationLimit.

"test_first_observation_wins"
u := key value: 'd' value: 'a'.
log := (PBReadLog empty record: u expected: 1) record: u expected: 2.
c that: 'rc6 test_first_observation_wins' is: (log expectedFor: u ifAbsent: ['none']) equals: 1.
c that: 'one precondition' is: log preconditions size equals: 1.
before := PBReadLog empty.
c that: 'a record answers a new log and leaves the receiver unchanged'
  is: { (before record: u expected: 1) == before. before preconditions size } equals: { false. 0 }.

"test_escalation_after_limit"
log := PBReadLog empty.
0 to: limit do: [:i | log := log record: (key value: 'd' value: i) expected: i].
c that: 'the 1025th fine unit makes the root whole' isTrue: (log isWhole: 'd').
c that: 'rc6 test_escalation_after_limit'
  isTrue: ((log preconditions select: [:a | a key root = 'd']) allSatisfy: [:a | a key kind == #whole]).
c that: 'one #whole unit is left' is: (log preconditions collect: [:a | a key]) asArray
  equals: { PBUnit kind: #whole root: 'd' key: nil index: nil }.
c that: 'without a wholeToken block the escalation expects nil'
  is: (log expectedFor: (PBUnit kind: #whole root: 'd' key: nil index: nil) ifAbsent: ['none']) equals: nil.

"test_limit_value_and_no_escalation_at_the_limit"
c that: 'the limit is 1024' is: limit equals: 1024.
log := PBReadLog empty.
0 to: limit - 1 do: [:i | log := log record: (key value: 'd' value: i) expected: i].
c that: 'rc6 test_limit_value_and_no_escalation_at_the_limit'
  is: { log isWhole: 'd'. log preconditions size } equals: { false. 1024 }.
c that: 'the units keep their first-record order'
  is: { log preconditions first key key. log preconditions last key key } equals: { 0. 1023 }.

"test_escalation_is_per_root_and_keeps_other_roots"
log := (PBReadLog empty record: (key value: 'e' value: 'k') expected: 7)
  record: (PBUnit kind: #cell root: nil key: 'c' index: nil) expected: 8.
0 to: limit do: [:i | log := log record: (PBUnit kind: #element root: 'd' key: i index: nil) expected: i].
pre := log preconditions.
c that: 'rc6 test_escalation_is_per_root_and_keeps_other_roots'
  is: { log isWhole: 'e'.
        log expectedFor: (key value: 'e' value: 'k') ifAbsent: ['none'].
        log expectedFor: (PBUnit kind: #cell root: nil key: 'c' index: nil) ifAbsent: ['none'].
        ((pre select: [:a | a key root = 'd']) collect: [:a | a key]) asArray }
  equals: { false. 7. 8. { PBUnit kind: #whole root: 'd' key: nil index: nil } }.

"test_escalation_takes_the_base_token_of_the_root"
log := PBReadLog wholeToken: [:root | { 'base'. root }].
0 to: limit do: [:i | log := log record: (key value: 'd' value: i) expected: i].
c that: 'rc6 test_escalation_takes_the_base_token_of_the_root'
  is: (log expectedFor: (PBUnit kind: #whole root: 'd' key: nil index: nil) ifAbsent: ['none']) equals: { 'base'. 'd' }.
c that: 'the 1024th unit does not call the block' is: ([ | l calls |
    calls := 0.
    l := PBReadLog wholeToken: [:root | calls := calls + 1. 'token'].
    0 to: limit - 1 do: [:i | l := l record: (key value: 'd' value: i) expected: i].
    calls] value) equals: 0.

"test_escalation_computes_the_base_token_outside_the_log_lock. The log has no lock: it is a value in
 its holder, an Atom, replaced by compare-and-swap. PBReadLog record:expected:in: computes the base
 token of an escalation once, outside any compare-and-swap (rc6 ReadLog.record: outside the log's lock),
 then installs it; a lost compare-and-swap installs again on the newer log without computing it again.
 Here the block records into the holder itself while it runs: that record lands, and the block runs once."
held := OrderedCollection new.
holder := Atom on: (PBReadLog wholeToken: [:root |
  held add: #free.
  PBReadLog record: (PBUnit kind: #cell root: nil key: 'during' index: nil) expected: 1 in: holder.
  { 'base'. root }]).
0 to: limit do: [:i | PBReadLog record: (key value: 'd' value: i) expected: i in: holder].
log := holder value.
c that: 'rc6 test_escalation_computes_the_base_token_outside_the_log_lock'
  is: { held asArray. (log preconditions collect: [:a | a key]) asArray. (log preconditions collect: [:a | a value]) asArray. log isWhole: 'd' }
  equals: { #(#free). { PBUnit kind: #cell root: nil key: 'during' index: nil. PBUnit kind: #whole root: 'd' key: nil index: nil }.
            { 1. { 'base'. 'd' } }. true }.

"Two escalations race: while A computes the base token, another record escalates the root first. The
 earlier #whole unit wins (first observation, R9): A's install finds the root whole and adds nothing,
 and A's block ran once."
held := OrderedCollection new.
holder := Atom on: (PBReadLog wholeToken: [:root |
  held add: #a.
  holder swap: [:l | l record: (PBUnit kind: #whole root: root key: nil index: nil) expected: 'first'].
  'second']).
0 to: limit do: [:i | PBReadLog record: (key value: 'd' value: i) expected: i in: holder].
log := holder value.
c that: 'the earlier escalation wins and the block ran once'
  is: { held asArray. (log preconditions collect: [:a | a key -> a value]) asArray }
  equals: { #(#a). { (PBUnit kind: #whole root: 'd' key: nil index: nil) -> 'first' } }.

"A range past the limit escalates through the holder the same way, the token computed once."
held := OrderedCollection new.
holder := Atom on: (PBReadLog wholeToken: [:root | held add: root. 'w']).
0 to: limit - 1 do: [:i | PBReadLog record: (key value: 'd' value: i) expected: i in: holder].
PBReadLog recordRange: (PBKeyRange root: 'd' index: nil low: nil high: nil lowInclusive: false highInclusive: false)
  covers: nil in: holder.
c that: 'a range escalates through the holder, the token computed once'
  is: { held asArray. holder value isWhole: 'd'. holder value ranges size } equals: { #('d'). true. 0 }.
c that: 'the holder answers the log it installed' is: (PBReadLog record: (key value: 'e' value: 1) expected: 1 in: holder) == holder value
  equals: true.

"test_fine_records_after_whole_are_covered"
log := PBReadLog empty recordRange: (PBKeyRange root: 'd' index: nil low: (PBKeys orderKey: 1) high: (PBKeys orderKey: 5)
  lowInclusive: true highInclusive: false).
log := log record: (key value: 'd' value: 'a') expected: 1.
log := log record: (PBUnit kind: #whole root: 'd' key: nil index: nil) expected: 'token'.
log := log record: (key value: 'd' value: 'b') expected: 2.
log := log recordRange: (PBKeyRange root: 'd' index: nil low: (PBKeys orderKey: 6) high: (PBKeys orderKey: 9)
  lowInclusive: true highInclusive: true).
c that: 'rc6 test_fine_records_after_whole_are_covered'
  is: { log isWhole: 'd'. (log preconditions collect: [:a | a key -> a value]) asArray. log ranges asArray }
  equals: { true. { (PBUnit kind: #whole root: 'd' key: nil index: nil) -> 'token' }. #() }.
c that: 'a root the log does not hold is not whole' is: (log isWhole: 'e') equals: false.

"test_ranges_are_recorded_once_in_order"
r1 := PBKeyRange root: 'd' index: nil low: (PBKeys orderKey: 1) high: nil lowInclusive: true highInclusive: true.
r2 := PBKeyRange root: 'd' index: 'by_date' low: nil high: (PBKeys orderKey: 10) lowInclusive: false highInclusive: true.
log := ((PBReadLog empty recordRange: r1) recordRange: r2) recordRange: r1.
c that: 'rc6 test_ranges_are_recorded_once_in_order' is: log ranges asArray equals: { r1. r2 }.

"test_absent_is_a_distinct_expected_value"
u := PBUnit kind: #cell root: nil key: 'c' index: nil.
log := (PBReadLog empty record: u expected: PBTokens absent) record: u expected: 1.
c that: 'rc6 test_absent_is_a_distinct_expected_value'
  is: (PBTokens same: (log expectedFor: u ifAbsent: ['none']) as: PBTokens absent) equals: true.
c that: '#absent is neither nil nor 0'
  is: { PBTokens absent = nil. PBTokens absent = 0. PBTokens same: PBTokens absent as: (PBKeys exactToken: nil) }
  equals: { false. false. false }.

"test_concurrent_records_lose_nothing: four actors record 200 units each into one log by swap:."
holder := Atom on: PBReadLog empty.
futures := (1 to: 4) asArray collect: [:t | LogWriter new asActor record: holder thread: t].
(Future whenAll: futures) wait.
c that: 'rc6 test_concurrent_records_lose_nothing' is: holder value preconditions size equals: 800.

"Ranges count toward the limit with the fine units (R66), and the range past the limit escalates."
log := PBReadLog wholeToken: [:root | 'whole'].
0 to: limit - 2 do: [:i | log := log record: (key value: 'd' value: i) expected: i].
log := log recordRange: r1.
c that: 'a range is a fine precondition: 1024 with the units' is: { log isWhole: 'd'. log ranges size } equals: { false. 1 }.
log := log recordRange: r2.
c that: 'the range past the limit escalates' is: { log isWhole: 'd'. log ranges size. log preconditions size } equals: { true. 0. 1 }.

"A range that covers another replaces it, and the count stays (rc6 record_range(covers=))."
r1 := PBKeyRange root: 'w' index: nil low: (PBKeys orderKey: 'a') high: (PBKeys orderKey: 'c') lowInclusive: true highInclusive: true.
r2 := PBKeyRange root: 'w' index: nil low: (PBKeys orderKey: 'a') high: (PBKeys orderKey: 'f') lowInclusive: true highInclusive: true.
log := (PBReadLog empty recordRange: r1) recordRange: r2 covers: r1.
c that: 'ranges widen: the wider range replaces the one it covers' is: log ranges asArray equals: { r2 }.
log := log recordRange: r2 covers: r1.
c that: 'widening again changes nothing' is: log ranges asArray equals: { r2 }.
c that: 'a covered range not recorded is ignored' is: ((PBReadLog empty recordRange: r2 covers: r1) ranges asArray) equals: { r2 }.

"caughtUp:expected: replaces the expected value of a recorded unit (R69), and only of a recorded one."
whole := PBUnit kind: #whole root: 'd' key: nil index: nil.
log := (PBReadLog empty record: whole expected: 'base') caughtUp: whole expected: 'newer'.
c that: 'the catch-up replaces the expected token' is: (log expectedFor: whole ifAbsent: ['none']) equals: 'newer'.
c that: 'a unit not recorded cannot be caught up' signals: KeyNotFound during: [PBReadLog empty caughtUp: whole expected: 'x'].
c that: 'the catch-up rounds are 3' is: PBReadLog indexCatchUpRounds equals: 3.
c that: 'includes: is about the unit itself, not its cover'
  is: { log includes: whole. log includes: (key value: 'd' value: 'a') } equals: { true. false }.

"Non-fine units of a root are kept when it becomes whole (rc6 _make_whole drops the _FINE_KINDS only)."
dUnits := { PBUnit kind: #rootPresence root: 'd' key: nil index: nil. PBUnit kind: #indexDefs root: 'd' key: nil index: nil }.
log := PBReadLog empty.
dUnits do: [:each | log := log record: each expected: 'p'].
log := (log record: (key value: 'd' value: 'x') expected: 1) record: whole expected: 'w'.
c that: 'root presence and index definitions stay' is: (log preconditions collect: [:a | a key]) asArray
  equals: dUnits , { whole }.
c report displayNl.
