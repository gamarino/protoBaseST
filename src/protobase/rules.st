"protoBaseST: rule levels, commit reports and audits of the semantic layer (plan phase 5, Task 12; proto_db
 v2.0.0rc6 semantic/rules.py).

 An operational rule (a constraint declared enforced=False) has a level (PBCatalogModel ruleLevels): described (never
 checked), warned or audited (both checked by every commit on the entities it writes, PBComposition checkedLevels).
 A rule_level statement in force sets the level, a rule_exception statement in force exempts one entity from the rule
 (PBStatements checks both; the composition applies the level). A structural rule (enforced) refuses at commit what
 violates it and takes neither.

  PBRules commitReports: aModel touched: anArray items: anItems reader: aReader
      rules.py commit_reports (:162): the reports of the rules at a checked level violated by the entities anArray
      ({ cell name. the record the commit writes } pairs) in the catalog aModel, with the statement items anItems
      (stored and the transaction's own): one PBItemMap {rule, kind 'commit', checked, conforming, exempted,
      violators} per rule with a violator, in rule order, without the version (the commit's build adds it under the
      root). checked counts the touched entities of the rule's type (or a subtype) it evaluated, exempted those an
      exception skipped; violators is at most reportSample cell names, in code-point order. Called by PBConstraints
      checkCommit:, at the commit's start, outside the root.
  PBRules audit: aRule in: aSession
      rules.py audit (:459): the audit of aRule ('Type.constraint', '<relationship>.key', or '<type>.<field>.required'
      for a required field, D92) over every stored entity of its type family in the transaction of aSession: it
      describes the committed version the transaction read, never its pending writes or statements, evaluated over a
      read-only snapshot of that version outside every lock (the evaluation records no precondition); then the cell
      names and each cell of the family are read through the transaction (CELL_NAMES and CELL preconditions, so a
      write that lands before the commit conflicts it) and the report is staged (PBTransaction >>
      _addAuditReport:report:, the key aRule of __semanticReports, or the absent root). Answers the report {rule,
      kind 'audit', version, checked, conforming, exempted, violators}.
  PBRules auditAt: aSnapshot rule: aRule
      rules.py audit_at (:481): the report audit:in: gives in a transaction that reads aSnapshot's version; nothing
      is written.

 Every rule is evaluated through PBConstraints evaluateRule:record:reader:what:, the one entry point that evaluates a
 rule over stored data, refused with the space root held (P-C): nothing here runs under the root. The reports the
 commit writes are built under the root by PBSemanticCommit reportsInto:current:state:version:writes: (engine code)."
Import from: 'protobase/errors'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/compose'.
Import from: 'protobase/statements'.
Import from: 'protobase/migrations'.
Import from: 'protobase/constraints'.

Object subclass: #PBRules.

"=== constants (rules.py) ============================================================================"

"The most violators a report names (REPORT_SAMPLE)."
PBRules class >> reportSample
  ^ 20.

PBRules class >> repr: aValue
  ^ PBStatements repr: aValue.

"The first reportSample elements of anArray."
PBRules class >> _sample: anArray
  ^ anArray size > self reportSample ifTrue: [anArray copyFrom: 1 to: self reportSample] ifFalse: [anArray].

"A report: a PBItemMap of rc6's fields, in its order."
PBRules class >> _report: aRule kind: aKind version: aVersionOrNil checked: aChecked conforming: aConforming exempted: anExempted violators: aViolators
  | out |
  out := PBItemMap new.
  out at: 'rule' put: aRule; at: 'kind' put: aKind.
  aVersionOrNil isNil ifFalse: [out at: 'version' put: aVersionOrNil].
  out at: 'checked' put: aChecked; at: 'conforming' put: aConforming; at: 'exempted' put: anExempted;
    at: 'violators' put: aViolators asArray.
  ^ out.

"=== exceptions (rules.py exempted) =================================================================="

"The cell names that the unqualified rule_exception statements in force among anItems exempt from aRule."
PBRules class >> exempted: anItems rule: aRule
  ^ (((PBStatements applicable: anItems qualifiers: nil) first)
    select: [:statement | (statement at: 'kind') = 'rule_exception' and: [(statement at: 'subject') = aRule]])
    collect: [:statement | (statement at: 'value') asArray first].

"=== commit reports (rules.py commit_reports :162) ==================================================="

PBRules class >> commitReports: aModel touched: anArray items: anItems reader: aReader
  | entities items tallies exemptions byCell |
  entities := aModel at: 'entities'.
  items := anItems asArray.
  tallies := Dictionary new.
  exemptions := Dictionary new.
  byCell := Dictionary new.
  anArray do: [:pair | byCell at: pair first put: pair last].
  (_PBNames sorted: byCell keys asArray) do: [:cell | | record typeName entity |
    record := byCell at: cell.
    typeName := PBMigrations typeNameOf: record.
    entity := typeName isNil ifTrue: [nil] ifFalse: [entities at: typeName ifAbsent: [nil]].
    (entity isNil or: [PBComposition atomsInEnds: entity]) ifFalse: [
      (entity at: 'constraints' ifAbsent: [#()]) asArray do: [:constraint |
        ((PBComposition checkedLevels includes: (PBComposition effectiveLevel: constraint))
            and: [(PBComposition uncheckedReason: entity of: constraint) isNil]) ifTrue: [| rule tally |
          rule := PBMigrations ruleName: typeName constraint: constraint.
          tally := tallies at: rule ifAbsentPut: [Array with: 0 with: 0 with: 0 with: OrderedCollection new].
          (exemptions includesKey: rule) ifFalse: [exemptions at: rule put: (self exempted: items rule: rule)].
          ((exemptions at: rule) includes: cell)
            ifTrue: [tally at: 3 put: (tally at: 3) + 1]
            ifFalse: [
              tally at: 1 put: (tally at: 1) + 1.
              (PBConstraints evaluateRule: constraint record: record reader: aReader what: 'An operational rule')
                ifTrue: [tally at: 2 put: (tally at: 2) + 1]
                ifFalse: [(tally at: 4) addLast: cell]]]]]].
  ^ ((_PBNames sorted: tallies keys asArray) select: [:rule | ((tallies at: rule) at: 4) notEmpty])
    collect: [:rule | | tally |
      tally := tallies at: rule.
      self _report: rule kind: 'commit' version: nil checked: (tally at: 1) conforming: (tally at: 2)
        exempted: (tally at: 3) violators: (self _sample: (_PBNames sorted: (tally at: 4) asArray))].

"=== audits (rules.py :197-485) ======================================================================"

"A session over a read-only snapshot of aSession's version (aSession itself when it is one): what an evaluation
 reads through records no precondition (rules.py _unrecorded, D73)."
PBRules class >> unrecorded: aSession
  | tr |
  tr := aSession transaction.
  tr isNil ifTrue: [^ aSession].
  ^ (tr database snapshotAt: tr snapshotRef) semanticSession.

PBRules class >> _rpartition: aString
  | dot |
  dot := PBStatements _lastDot: aString.
  dot = 0 ifTrue: [^ { ''. ''. aString }].
  ^ { aString copyFrom: 1 to: dot - 1. '.'. aString copyFrom: dot + 1 to: aString size }.

"{ declaring type name. field element } when aRule is '<type>.<field>.required' and <type> declares the current
 required field <field> (D92), else nil (rules.py required_rule)."
PBRules class >> requiredRule: aModel rule: aRule
  | head parts entity element |
  (PBStatements _isText: aRule) ifFalse: [^ nil].
  head := self _rpartition: aRule.
  ((head at: 2) notEmpty and: [(head at: 3) = 'required']) ifFalse: [^ nil].
  parts := self _rpartition: head first.
  (parts at: 2) isEmpty ifTrue: [^ nil].
  entity := (aModel at: 'entities') at: parts first ifAbsent: [nil].
  (entity isNil or: [entity includesKey: 'roles']) ifTrue: [^ nil].
  element := (entity at: 'attributes' ifAbsent: [#()]) asArray
    detect: [:e | (e at: 'name') = (parts at: 3) and: [(e includesKey: 'inherited_from') not]] ifNone: [nil].
  (element isNil or: [(element at: 'kind' ifAbsent: ['field']) ~= 'field'
      or: [(PBComposition _truthy: (element at: 'required' ifAbsent: [nil])) not
      or: [PBComposition _truthy: (element at: 'retired' ifAbsent: [nil])]]]) ifTrue: [^ nil].
  ^ { parts first. element }.

"{ declaring type name. constraint } of the operational rule aRule ('Type.constraint') of aModel; a rule the catalog
 does not hold, a structural one or one that cannot be checked is PBValidationError (rules.py _find_rule)."
PBRules class >> findRule: aModel rule: aRule
  | parts entity constraint relationship level reason marked |
  parts := self _rpartition: aRule.
  entity := (aModel at: 'entities') at: parts first ifAbsent: [nil].
  constraint := entity isNil ifTrue: [nil] ifFalse: [(entity at: 'constraints' ifAbsent: [#()]) asArray
    detect: [:c | (c at: 'name') = (parts at: 3) and: [(c includesKey: 'inherited_from') not]] ifNone: [nil]].
  constraint isNil ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog holds no rule ' , (self repr: aRule) , ' (Type.constraint)'].
  relationship := PBComposition atomsInEnds: entity.
  level := relationship
    ifTrue: [PBComposition reportedLevel: entity of: constraint]
    ifFalse: [PBComposition effectiveLevel: constraint].
  level = 'structural' ifTrue: [
    ^ PBValidationError signal: (self repr: aRule) , ' is a structural rule: the commit refuses what violates it, so '
      , 'there is nothing to audit'].
  marked := constraint copy.
  relationship
    ifTrue: [
      marked at: 'enforced' put: true; at: 'atoms_enforced' put: true.
      reason := PBComposition unenforcedReason: entity of: marked]
    ifFalse: [
      marked at: 'level' put: 'audited'.
      reason := PBComposition uncheckedReason: entity of: marked].
  reason isNil ifFalse: [
    ^ PBValidationError signal: (self repr: aRule) , ' cannot be audited: '
      , (reason copyReplaceAll: 'checked at commit' with: 'audited')].
  ^ { parts first. constraint }.

"{ relationship. key } when aRule is '<relationship>.key' of a relationship of aModel that has a key (Task 21, D84),
 else nil (rules.py key_rule)."
PBRules class >> keyRule: aModel rule: aRule
  | parts entity |
  (PBStatements _isText: aRule) ifFalse: [^ nil].
  parts := self _rpartition: aRule.
  ((parts at: 2) notEmpty and: [(parts at: 3) = 'key']) ifFalse: [^ nil].
  entity := (aModel at: 'entities') at: parts first ifAbsent: [nil].
  (entity isNil or: [(entity includesKey: 'roles') not
      or: [(PBComposition _truthy: (entity at: 'key' ifAbsent: [nil])) not]]) ifTrue: [^ nil].
  ^ { parts first. (entity at: 'key') asArray }.

"The reader a session over a snapshot evaluates its records with (rc6 session._operations().reader), and the entity
 reader that converts them: { entities. reader }."
PBRules class >> _readerOf: aSnapshotSession
  | entities |
  entities := PBEntityReader on: aSnapshotSession.
  ^ { entities. entities conceptReader: entities schema }.

"{ report. the cell names read } of aConstraint (named aLabel) over every entity of aTypeName or a subtype in the
 version of aSnapshotSession, read through its composition; the cells of the type family are the names read
 (rules.py _evaluated_over and _tally)."
PBRules class >> evaluatedOver: aSnapshotSession label: aLabel type: aTypeName constraint: aConstraint exempt: anExempt
  | snapshot found readers checked conforming exempted violators |
  snapshot := aSnapshotSession snapshot.
  found := PBMigrations familyRecords: aSnapshotSession _verified type: aTypeName transaction: snapshot.
  readers := self _readerOf: aSnapshotSession.
  checked := 0. conforming := 0. exempted := 0.
  violators := OrderedCollection new.
  found last do: [:pair |
    (anExempt includes: pair first)
      ifTrue: [exempted := exempted + 1]
      ifFalse: [
        checked := checked + 1.
        (PBConstraints evaluateRule: aConstraint record: pair last reader: readers last what: 'An operational rule')
          ifTrue: [conforming := conforming + 1]
          ifFalse: [violators addLast: pair first]]].
  ^ { self _report: aLabel kind: 'audit' version: snapshot version checked: checked conforming: conforming
      exempted: exempted violators: (self _sample: violators asArray).
    found first }.

"{ report. the cell names read } of aConstraint of the relationship aRelationship over its stored atoms in the
 version of aSnapshotSession (rules.py _atoms_over): checked counts the atoms, a violator is the owner whose end holds
 a violating atom; the cell names read are every cell of the owner type's family. An atom has no cell, so no
 exception exempts one."
PBRules class >> atomsOver: aSnapshotSession rule: aRule relationship: aRelationship constraint: aConstraint
  | model snapshot owner found readers tally violators |
  model := aSnapshotSession _verified.
  snapshot := aSnapshotSession snapshot.
  owner := PBMigrations atomOwner: model relationship: aRelationship.
  found := owner isNil
    ifTrue: [{ #(). #() }]
    ifFalse: [PBMigrations familyRecords: model type: owner first transaction: snapshot].
  readers := self _readerOf: aSnapshotSession.
  tally := owner isNil
    ifTrue: [{ 0. #() }]
    ifFalse: [PBConstraints atomTally: aConstraint end: owner last records: found last
      convert: [:record :cell | readers first convert: record
        entity: (cell isNil ifTrue: [nil] ifFalse: [PBMutableObject name: cell]) schema: readers first schema]
      reader: readers last what: 'The audit of ' , (self repr: aRule)].
  violators := _PBNames sorted: tally last asSet asArray.
  ^ { self _report: aRule kind: 'audit' version: snapshot version checked: tally first
      conforming: tally first - violators size exempted: 0 violators: (self _sample: violators).
    found first }.

"{ report. the cell names read } of aRule over the version of aSnapshotSession (rules.py _audit_over)."
PBRules class >> auditOver: aSnapshotSession rule: aRule
  | model required found |
  model := aSnapshotSession _verified.
  required := self requiredRule: model rule: aRule.
  required isNil ifFalse: [
    ^ self evaluatedOver: aSnapshotSession label: aRule type: required first
      constraint: (PBComposition requiredConstraint: required first of: required last)
      exempt: (self exempted: aSnapshotSession _statementItems rule: aRule)].
  found := self findRule: model rule: aRule.
  (PBComposition atomsInEnds: ((model at: 'entities') at: found first)) ifTrue: [
    ^ self atomsOver: aSnapshotSession rule: aRule relationship: found first constraint: found last].
  ^ self evaluatedOver: aSnapshotSession label: aRule type: found first constraint: found last
    exempt: (self exempted: aSnapshotSession _statementItems rule: aRule).

"{ report. the cell names read } of the key aRule ('<relationship>.key') in the version of aSnapshotSession (rules.py
 _key_audit_over): its violators are the owners whose end holds two atoms with one value of the key."
PBRules class >> keyAuditOver: aSnapshotSession rule: aRule
  | model found owner snapshot records readers violators |
  model := aSnapshotSession _verified.
  found := self keyRule: model rule: aRule.
  owner := ((((model at: 'entities') at: found first) at: 'roles') asArray
    detect: [:r | (r at: 'name') = found last first]) at: 'target'.
  snapshot := aSnapshotSession snapshot.
  records := PBMigrations familyRecords: model type: owner transaction: snapshot.
  readers := self _readerOf: aSnapshotSession.
  violators := PBConstraints keyViolators: model relationship: found first key: found last records: records last
    convert: [:record :handle | readers first convert: record entity: handle schema: readers first schema]
    reader: readers last.
  ^ { self _report: aRule kind: 'audit' version: snapshot version checked: records last size
      conforming: records last size - violators size exempted: 0 violators: (self _sample: violators).
    records first }.

"rules.py audit_key: the audit of the key aRule in the transaction of aSession, recorded."
PBRules class >> auditKey: aRule in: aSession
  ^ self auditKey: aRule over: (self unrecorded: aSession) in: aSession.

"auditKey:in: over anUnrecorded, the session over aSession's version that records nothing (unrecorded:), made once
 by the caller (ledger line 203: rc6 makes it twice per audit, here audit:in: makes it once)."
PBRules class >> auditKey: aRule over: anUnrecorded in: aSession
  | unrecorded model found result tr |
  unrecorded := anUnrecorded.
  model := unrecorded _verified.
  found := self keyRule: model rule: aRule.
  found isNil ifTrue: [
    ^ PBValidationError signal: 'The semantic catalog holds no relationship key ' , (self repr: aRule)
      , ' (Relationship.key)'].
  (PBComposition _truthy: (((model at: 'entities') at: found first) at: 'key_enforced' ifAbsent: [nil])) ifTrue: [
    ^ PBValidationError signal: (self repr: aRule) , ' is an enforced key: the commit refuses what violates it, so '
      , 'there is nothing to audit'].
  result := self keyAuditOver: unrecorded rule: aRule.
  tr := aSession _writingTransaction.
  PBMigrations readThrough: tr names: result last.
  tr _addAuditReport: aRule report: result first.
  ^ result first.

PBRules class >> audit: aRule in: aSession
  | unrecorded result tr |
  unrecorded := self unrecorded: aSession.
  (self keyRule: unrecorded _verified rule: aRule) isNil ifFalse: [^ self auditKey: aRule over: unrecorded in: aSession].
  tr := aSession _writingTransaction.
  result := self auditOver: unrecorded rule: aRule.
  PBMigrations readThrough: tr names: result last.
  tr _addAuditReport: aRule report: result first.
  ^ result first.

PBRules class >> auditAt: aSnapshot rule: aRule
  | session |
  session := aSnapshot semanticSession.
  (self keyRule: session _verified rule: aRule) isNil ifFalse: [^ (self keyAuditOver: session rule: aRule) first].
  ^ (self auditOver: session rule: aRule) first.
