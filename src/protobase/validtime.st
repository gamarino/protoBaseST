"-- validtime.st: record periods and lineages, the valid time of the semantic read layer --

Phase 3 of the rc6 parity programme, Task 13 (proto_db v2.0.0rc6 semantic/expressions.py period_holds :210, Periods
:233; semantic/entities.py the lineage keys :1065-1080, _bounds :1097, _now :1106, resolve_lineage :1118,
_instant_text :1163; decisions D108, D109 and D111 of proto_db). A record period (D109) is the validity a type of the
catalog declares, {start, end, kind}: the names of the two fields that bound it and their kind, 'date' or 'datetime'.
A record holds at an instant t when start <= t < end, an absent end open and an absent start never holding. A lineage
(D111) joins the records that succeed one another in the world: the cell of a superseded record holds its successors
under the key '~successors', and the cell of a successor its predecessors under '~predecessors' (tuples of handles,
written by supersede, a write of phase 5).

  PBPeriods class >> holds: aBounds at: anInstant
      whether the bounds { start. end } hold at anInstant: start <= anInstant < end, nil for an absent bound (an
      absent end is open, an absent start never holds). Bounds that do not order with anInstant are
      PBValidationError
  PBPeriods class >> boundsOf: aRecord period: aPeriod
      { start. end } of aRecord's period as stored, each nil when it holds no value (nil, MISSING, UNKNOWN or
      NO_VALUE): rc6's _bounds
  PBPeriods class >> period: aPeriod holds: aRecord at: anInstant owner: aTypeName
      rc6's period_holds (PBExpressionEvaluator periodHolds:record:instant:owner:): an instant of another kind than
      the period's, or bounds that do not compare with it, are PBValidationError with rc6's texts
  PBPeriods class >> nowFor: aPeriod record: aRecord
      rc6's _now, the instant 'now' a lineage is read at without a date: today in UTC for a period of dates; the
      current UTC instant for one of datetimes, naive when aRecord's start is naive (a naive and an aware datetime
      do not compare)
  PBPeriods instant: anInstantOrNil periods: aDictionary [recomputed: aCollection]
      rc6's Periods: the record periods a read keeps records by, aDictionary type name -> validity, read at
      anInstantOrNil (nil: every period). holds: aRecord answers whether the record is read: always, unless its type
      has a period and the instant is outside it. A PBMembers read at a session date keeps its members by one
      (PBEntityReader holding:schema:), and a query by another (semquery.st, plan Task 14a): aCollection holds the
      { type name. attribute } of each maintained aggregate over members with a period, which a query at the
      instant computes (recomputes:name:), and seen (a query's periods only) the types with a period holds: was asked about (the types
      a query at no date says it read every period of)
  PBLineage class >> predecessorsKey, successorsKey
      '~predecessors' and '~successors'
  PBLineage class >> linksOf: aRecord key: aKey
      the handles aRecord holds under the lineage key aKey, in the order they were written; empty when none
  PBLineage class >> resolve: aHandle reader: aReader schema: aSchema at: anInstantOrNil
      rc6's resolve_lineage: { handle. record } of the member of the lineage of aHandle whose period holds at
      anInstantOrNil (nil: now, nowFor:record:), or nil when none holds then (a lapsed fact, or a cell that no
      longer exists). Cells are read through aReader (cell:, the record converted). From the cell given, the search
      walks backward through predecessors while the instant is before a member's start, and forward through
      successors while it is at or after a member's end. A target without a period is PBValidationError, and more
      than one member holding at the instant (a lineage a split made) is PBValidationError naming them, rc6's texts:
      a role follows one member, never a silent pick

The entity reader (entities.st) reads with these: navigate:from: follows a one end bound by lineage, PBMembers keeps
the members whose period holds at the session's date, and lineageOf: lists a lineage. Nothing here is cached."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/keys'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/statements'.
Import from: 'protobase/migrations'.
Import from: 'protobase/evaluate'.
Import from: 'protobase/semjson'.

Object subclass: #PBPeriods instanceVariableNames: 'instant periods recomputed seen'.
Object subclass: #PBLineage.

"=== PBPeriods ========================================================================================"

PBPeriods class >> new
  ^ PBUserError signal: 'PBPeriods is made with PBPeriods instant: anInstantOrNil periods: aDictionary'.

"The periods a session's reads keep records by: immutable, so a PBMembers holding them may be shared."
PBPeriods class >> instant: anInstantOrNil periods: aDictionary
  ^ self basicNew _setInstant: anInstantOrNil periods: aDictionary recomputed: #() seen: nil.

"The periods of one query (rc6's Periods of _query): seen collects the types holds: was asked about, so the object
 belongs to the one query that made it and is never shared."
PBPeriods class >> instant: anInstantOrNil periods: aDictionary recomputed: aCollection
  ^ self basicNew _setInstant: anInstantOrNil periods: aDictionary recomputed: aCollection seen: Set new.

PBPeriods >> _setInstant: anInstantOrNil periods: aDictionary recomputed: aCollection seen: aSetOrNil
  "Runs once, on a fresh instance."
  periods isNil ifFalse: [^ PBUserError signal: 'PBPeriods is initialised once'].
  instant := anInstantOrNil.
  periods := aDictionary.
  recomputed := aCollection asArray.
  seen := aSetOrNil.
  ^ self.

PBPeriods >> instant
  ^ instant.

PBPeriods >> periods
  ^ periods.

"Whether a query at the instant computes the maintained aggregate aName of a record of aTypeName over the members
 that hold then, instead of reading its stored value (rc6's _recomputed)."
PBPeriods >> recomputes: aTypeName name: aName
  ^ recomputed anySatisfy: [:pair | pair first = aTypeName and: [pair last = aName]].

"The types with a period whose records holds: was asked about (rc6's Periods.seen): what a query read; empty for
 a session's periods, which record nothing."
PBPeriods >> seen
  ^ seen isNil ifTrue: [Set new] ifFalse: [seen copy].

"Whether aRecord is read (rc6's Periods.holds): always, unless its type has a period and the instant is outside it."
PBPeriods >> holds: aRecord
  | owner period |
  owner := PBMigrations typeNameOf: aRecord.
  period := owner isNil ifTrue: [nil] ifFalse: [periods at: owner ifAbsent: [nil]].
  period isNil ifTrue: [^ true].
  seen isNil ifFalse: [seen add: owner].
  ^ instant isNil or: [self class period: period holds: aRecord at: instant owner: owner].

PBPeriods class >> _isAbsent: aValue
  ^ aValue isNil or: [PBExpressionEvaluator _isAbsent: aValue].

PBPeriods class >> boundsOf: aRecord period: aPeriod
  ^ #('start' 'end') collect: [:bound |
    | value |
    value := PBExpressionEvaluator storedStep: aRecord name: (aPeriod at: bound).
    (self _isAbsent: value) ifTrue: [nil] ifFalse: [value]].

PBPeriods class >> holds: aBounds at: anInstant
  | start end |
  start := aBounds first.
  end := aBounds last.
  (self _isAbsent: start) ifTrue: [^ false].
  (self _compare: start with: anInstant) <= 0 ifFalse: [^ false].
  ^ (self _isAbsent: end) or: [(self _compare: anInstant with: end) < 0].

"a <=> b by order key; values of different ranks do not order (Python's TypeError), PBValidationError."
PBPeriods class >> _compare: a with: b
  | ka kb |
  ka := PBKeys orderKey: a.
  kb := PBKeys orderKey: b.
  ka rank = kb rank ifFalse: [
    ^ PBValidationError signal: 'A period and the instant it is read at do not compare: '
      , (PBExpressionEvaluator describeOperand: a) , ' and ' , (PBExpressionEvaluator describeOperand: b)].
  ^ ka compareWith: kb.

PBPeriods class >> period: aPeriod holds: aRecord at: anInstant owner: aTypeName
  ^ PBExpressionEvaluator periodHolds: aPeriod record: aRecord instant: anInstant owner: aTypeName.

PBPeriods class >> nowFor: aPeriod record: aRecord
  | now start |
  now := DateTime nowUTC.
  (aPeriod at: 'kind') = 'date' ifTrue: [^ now date].
  start := (self boundsOf: aRecord period: aPeriod) first.
  ((start isClassObject not and: [start isKindOf: DateTime]) and: [start isNaive]) ifFalse: [^ now].
  ^ DateTime year: now year month: now month day: now day hour: now hour minute: now minute second: now second
    microsecond: now microsecond fold: 0 zone: nil.

"=== PBLineage ========================================================================================"

PBLineage class >> new
  ^ PBUserError signal: 'PBLineage answers class-side messages only'.

PBLineage class >> predecessorsKey
  ^ '~predecessors'.

PBLineage class >> successorsKey
  ^ '~successors'.

"Both lineage keys, predecessors first (rc6's LINEAGE_KEYS): system data of a record, never elements of its type."
PBLineage class >> keys
  ^ { self predecessorsKey. self successorsKey }.

PBLineage class >> linksOf: aRecord key: aKey
  | found |
  found := PBExpressionEvaluator storedStep: aRecord name: aKey.
  (found isNil or: [found == PBMissing default]) ifTrue: [^ #()].
  ^ found asArray.

"Whether aPeriod (a type's validity, or nil) declares a period."
PBLineage class >> _isPeriod: aPeriod
  ^ aPeriod notNil and: [(PBCatalogModel _isFalsy: aPeriod) not].

PBLineage class >> resolve: aHandle reader: aReader schema: aSchema at: anInstantOrNil
  | record typeName period instant holding seen frontier |
  record := aReader cell: aHandle name.
  record isNil ifTrue: [^ nil].
  typeName := PBMigrations typeNameOf: record.
  period := (aSchema has: typeName) ifTrue: [(aSchema _entity: typeName) at: 'validity' ifAbsent: [nil]] ifFalse: [nil].
  (self _isPeriod: period) ifFalse: [
    ^ PBValidationError signal: 'The role bound by lineage designates ' , (PBStatements repr: aHandle name) , ', a '
      , (PBStatements repr: typeName) , ', which has no period; a lineage is read at a date'].
  instant := anInstantOrNil isNil ifTrue: [PBPeriods nowFor: period record: record] ifFalse: [anInstantOrNil].
  holding := OrderedCollection new.
  seen := Set with: aHandle name.
  frontier := OrderedCollection with: { aHandle. record }.
  [frontier isEmpty] whileFalse: [
    | following |
    following := OrderedCollection new.
    frontier do: [:pair |
      | owner start backward |
      owner := PBMigrations typeNameOf: pair last.
      (PBPeriods period: period holds: pair last at: instant owner: owner)
        ifTrue: [holding addLast: pair]
        ifFalse: [
          start := (PBPeriods boundsOf: pair last period: period) first.
          backward := start notNil and: [(PBPeriods _compare: instant with: start) < 0].
          (self linksOf: pair last key: (backward ifTrue: [self predecessorsKey] ifFalse: [self successorsKey]))
            do: [:link |
              (seen includes: link name) ifFalse: [
                | found |
                seen add: link name.
                found := aReader cell: link name.
                found isNil ifFalse: [following addLast: { link. found }]]]]].
    frontier := following].
  holding size > 1 ifTrue: [
    ^ PBValidationError signal: 'The lineage of ' , (PBStatements repr: aHandle name) , ' has '
      , holding size printString , ' members whose period holds at ' , (self instantText: instant) , ': '
      , (PBStatements repr: (holding collect: [:pair | pair first name]) asArray asSortedCollection asArray)
      , '; a role bound by lineage follows one of them.  Read the lineage (SemanticSession.lineage) and name the '
      , 'member meant, or read at another date'].
  ^ holding isEmpty ifTrue: [nil] ifFalse: [holding first].

"rc6's _instant_text: a date or a datetime in ISO 8601, anything else as Python's repr."
PBLineage class >> instantText: anInstant
  (anInstant isClassObject not and: [(anInstant isKindOf: CalendarDate) or: [anInstant isKindOf: DateTime]])
    ifTrue: [^ PBSemanticJson toJson: anInstant].
  ^ PBStatements repr: anInstant.
