"-- model.st: the semantic model view of a version (plan phase 3, Task 19; the read API sketch, S3-A, S3-L, S3-D,
decisions P3-2, P3-3, P3-9, P3-27 and P3-37 to P3-41) --

aSnapshot model answers a PBModelView: the semantic model of that version, read with Smalltalk messages. It is a
front end over the version's PBSemanticSession (semsession.st, proto_db v2.0.0rc6 semantic(snapshot)): every
answer is the session's, so it answers as rc6's session does, and nothing here reads the database another way.

PBModelView (immutable; aSnapshot model, or PBModelView on: aSemanticSession):

  entities, entitiesMatching: aText
                         rc6's list_entities(filter) rows (type_name, label, meaning), each with 'cells', the cell
                         names of the entities of exactly that type in code-point order, as the agent's
                         list_entities gives them (operations.py:704)
  describe: aTypeName, describe: aTypeName qualifiers: aDictionary
                         a PBDescription of rc6's describe; a name the catalog does not describe is
                         PBValidationError, rc6's text (P3-2)
  verifiedQueriesOf: aTypeName
                         rc6's verified_queries
  version, versionRef    the version number (an Integer) and the base64 text of its reference, which
                         aDatabase snapshotAt: takes back
  entityAt: aCellName    the entity's PBEntityVersion (rc6's get)
  extentOf: aTypeName    a PBModelQuery from ['extent', aTypeName] (modelquery.st)
  from: aSource via: aPath
                         a PBModelQuery from ['via', ['cell', name], step, ...]: aSource a PBEntityVersion (its
                         cell) or a cell name; aPath a dotted String ('deliveries.packages') or an Array of steps
  fromRoot: aRootName, fromRoot: aRootName via: aPath
                         a PBModelQuery from ['root', aRootName], or ['via', ['root', aRootName], step, ...]
  query: aTree           a PBModelQuery of rc6's tree as data (a Dictionary), as it is
  statements, statementsAbout: aSubject, statementsAbout: aSubject kind: aKind
                         rc6's statements(), statements(subject=, kind=): every statement of the version about aSubject (of
                         that kind), in commit order, each rc6's statement view
  lineageOf: anEntity    an Array of PBLineageMember (S3-L): rc6's lineage(handle), the session's (anEntity a
                         PBEntityVersion, a cell name or an identity handle)
  validAt: anInstant     a new PBModelView over the session validAt: anInstant (rc6's session valid_at, D111):
                         its navigation keeps the members whose period holds then
  instant                the instant of validAt:, nil for a view of now

PBEntityVersion (entities.st) answers the catalog's names through doesNotUnderstand: (S3-A, P3-27). This file adds
the class side describe of a type declaration (rc6's <SemanticClass>.describe(snapshot)), and:

  PBDescription          rc6's describe answer, read by its keys: attributeNamed:, roleNamed:, intentNamed: (a
                         PBDescribedElement or nil); attributes, roles, intents, constraints (Arrays of
                         PBDescribedElement); typeName, kind, meaning, label, provenance, notes (nil when absent),
                         migrations (an empty Array when absent); at: aKey (nil when absent: 'identified', 'key',
                         ...); asDictionary (rc6's dictionary, a copy)
  PBDescribedElement     one element of a description: name, kind, unit, provenance, meaning (nil when absent),
                         ast (the expression tree, rc6's expression['ast'], nil without an expression), at: aKey
                         ('cardinality', 'inverse', 'target', 'binding', 'ordered', 'languages', 'aliases',
                         'values_enforced', ...; nil when absent), asDictionary
  PBLineageMember        one member of a lineage (S3-L): entity (a PBEntityVersion read in the view), start, end
                         (nil while the period is open), predecessors and successors (Arrays of PBEntityVersion);
                         asDictionary, rc6's data form, each handle {'cell': name}
  PBBoundIntent          what a version answers for an intent's name (P3-37): name, version, intent (the
                         PBIntent), bind: aPBCall (the arguments bound to the intent's parameters, rc6's
                         _arguments) and invoke: aPBCall (bound, then refused: running an intent writes, phase 5)"

Import from: 'protobase/errors'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.
Import from: 'protobase/statements'.
Import from: 'protobase/declarations'.
Import from: 'protobase/extensions'.
Import from: 'protobase/semsession'.
Import from: 'protobase/entities'.
Import from: 'protobase/semquery'.
Import from: 'protobase/semdiag'.
Import from: 'protobase/agentread'.
Import from: 'protobase/modelquery'.

Object subclass: #PBModelView instanceVariableNames: 'session'.
Object subclass: #PBDescription instanceVariableNames: 'data'.
Object subclass: #PBDescribedElement instanceVariableNames: 'data'.
Object subclass: #PBLineageMember instanceVariableNames: 'view data'.
Object subclass: #PBBoundIntent instanceVariableNames: 'version intent'.

"=== PBModelView =============================================================================="

PBModelView class >> new
  ^ PBUserError signal: 'PBModelView new: a snapshot answers its model view (aSnapshot model)'.

PBModelView class >> on: aSession
  (aSession isClassObject not and: [aSession isKindOf: PBSemanticSession]) ifFalse: [
    ^ PBValidationError signal: 'PBModelView on: needs a PBSemanticSession, not ' , aSession printString].
  ^ self basicNew _setSession: aSession.

PBModelView >> _setSession: aSession
  "Runs once, on a fresh instance."
  session isNil ifFalse: [^ PBUserError signal: 'PBModelView is immutable'].
  session := aSession.
  ^ self.

PBModelView >> session
  ^ session.

PBModelView >> snapshot
  ^ session snapshot.

PBModelView >> instant
  ^ session validAt.

PBModelView >> _reader
  ^ PBEntityReader on: session.

PBModelView >> printOn: aStream
  aStream nextPutAll: 'PBModelView(version '; print: self version.
  session validAt isNil ifFalse: [aStream nextPutAll: ', valid at '; print: session validAt].
  aStream nextPut: $).

"--- the catalog ---"

PBModelView >> entities
  ^ self entitiesMatching: nil.

PBModelView >> entitiesMatching: aTextOrNil
  | listed byType |
  listed := session listEntities: aTextOrNil.
  byType := Dictionary new.
  (_PBNames sorted: self snapshot mutableNames asArray) do: [:name |
    (byType at: (PBMigrations cellTypeName: name) ifAbsentPut: [OrderedCollection new]) add: name].
  ^ listed collect: [:entity |
    | out |
    out := PBCatalogItems copy: entity.
    out at: 'cells' put: (byType at: (entity at: 'type_name') ifAbsent: [#()]) asArray.
    out].

PBModelView >> describe: aTypeName
  ^ PBDescription on: (session describe: aTypeName).

PBModelView >> describe: aTypeName qualifiers: aDictionary
  ^ PBDescription on: (session describe: aTypeName qualifiers: aDictionary).

PBModelView >> verifiedQueriesOf: aTypeName
  ^ session verifiedQueriesOf: aTypeName.

PBModelView >> version
  ^ self snapshot version.

PBModelView >> versionRef
  ^ self snapshot ref base64Encoded.

"rc6's statements() over the version: every statement, in commit order."
PBModelView >> statements
  ^ session statementsAbout: nil kind: nil status: nil.

"rc6's statements(subject=, kind=) over the version (session.py statements :1215)."
PBModelView >> statementsAbout: aSubject
  ^ session statementsAbout: aSubject kind: nil status: nil.

PBModelView >> statementsAbout: aSubject kind: aKind
  ^ session statementsAbout: aSubject kind: aKind status: nil.

"--- entities ---"

PBModelView >> entityAt: aCellName
  ^ self _reader versionAt: aCellName.

"An Array of PBLineageMember: the session's lineage of anEntity (P3-9, S3-L)."
PBModelView >> lineageOf: anEntity
  ^ (session lineageOf: (PBModelView _handleOf: anEntity)) collect: [:each | PBLineageMember view: self data: each].

"The identity handle anEntity names: a PBEntityVersion's entity, a cell name's handle, or a handle itself."
PBModelView class >> _handleOf: anEntity
  (anEntity isClassObject not and: [anEntity isKindOf: PBEntityVersion]) ifTrue: [
    anEntity entity isNil ifTrue: [
      ^ PBValidationError signal: 'A relationship atom without identity has no cell to name; name an entity'].
    ^ anEntity entity].
  (anEntity isString and: [anEntity isSymbol not]) ifTrue: [^ PBMutableObject name: anEntity].
  ^ anEntity.

"A new view over the session at anInstant (a CalendarDate or a DateTime; nil for now): the session's validAt:."
PBModelView >> validAt: anInstant
  ^ PBModelView on: (session validAt: anInstant).

"--- queries ---"

PBModelView >> _query: aFrom
  | tree |
  tree := PBItemMap new.
  tree at: 'from' put: aFrom.
  ^ PBModelQuery view: self tree: tree.

PBModelView >> extentOf: aTypeName
  ^ self _query: { 'extent'. aTypeName }.

PBModelView >> from: aSource via: aPath
  ^ self _query: { 'via'. { 'cell'. PBModelView _cellOf: aSource } } , (PBModelView _stepsOf: aPath).

PBModelView >> fromRoot: aRootName
  ^ self _query: { 'root'. aRootName }.

PBModelView >> fromRoot: aRootName via: aPath
  ^ self _query: { 'via'. { 'root'. aRootName } } , (PBModelView _stepsOf: aPath).

"A query of rc6's tree aTree (a Dictionary), copied."
PBModelView >> query: aTree
  (aTree isClassObject not and: [aTree isKindOf: Dictionary]) ifFalse: [
    ^ PBValidationError signal: 'query: takes a query tree, a Dictionary of rc6''s keys, not ' , aTree printString].
  ^ PBModelQuery view: self tree: (PBSemanticQueryEngine _copyTree: aTree).

"The cell name of a query's source: a PBEntityVersion's cell, or a cell name."
PBModelView class >> _cellOf: aSource
  (aSource isClassObject not and: [aSource isKindOf: PBEntityVersion]) ifTrue: [
    aSource cell isNil ifTrue: [
      ^ PBValidationError signal: 'from:via: needs an entity with a cell; a relationship atom without identity has none'].
    ^ aSource cell].
  (aSource isString and: [aSource isSymbol not]) ifTrue: [^ aSource].
  ^ PBValidationError signal: 'from:via: takes a PBEntityVersion or a cell name, not ' , aSource printString.

"The role steps of a via: a dotted String's parts, or an Array of steps as it is."
PBModelView class >> _stepsOf: aPath
  (aPath isString and: [aPath isSymbol not]) ifTrue: [^ (aPath subStrings: '.') asArray].
  (aPath isClassObject not and: [aPath isKindOf: Array]) ifTrue: [^ aPath copy].
  ^ PBValidationError signal: 'via: takes a dotted path String or an Array of role steps, not ' , aPath printString.

"=== the class side describe of a type declaration (rc6 classes.py _describe :308) =============="

"rc6's <SemanticClass>.describe() without a snapshot: refused, a description is per database and version."
PBExtension class >> describe
  ^ self describe: nil.

"The PBDescription of this declaration's type in aSnapshot (a PBSnapshot): aSnapshot model describe: typeName.
 Anything else is PBUserError, rc6's ProtoUserError with this class's name (rc6_refusal_texts.tsv, P3-41)."
PBExtension class >> describe: aSnapshot
  (aSnapshot isClassObject not and: [aSnapshot isKindOf: PBSnapshot]) ifFalse: [
    ^ PBUserError signal: self name , ' describe: takes a read snapshot (a PBSnapshot): the composition of a type is'
      , ' per database and per version, so there is no description without one'].
  self typeName isNil ifTrue: [
    ^ PBUserError signal: self name , ' declares no typeName: describe: describes a type declaration'].
  ^ aSnapshot model describe: self typeName.

"=== PBDescription ============================================================================"

PBDescription class >> new
  ^ PBUserError signal: 'PBDescription new: a model view describes a type (describe:)'.

PBDescription class >> on: aDescribed
  ^ self basicNew _setData: aDescribed.

PBDescription >> _setData: aDescribed
  "Runs once, on a fresh instance."
  data isNil ifFalse: [^ PBUserError signal: 'PBDescription is immutable'].
  data := aDescribed.
  ^ self.

"The value at aKey, a copy; nil when the description has no such key."
PBDescription >> at: aKey
  ^ PBCatalogItems copy: (data at: aKey ifAbsent: [nil]).

PBDescription >> asDictionary
  ^ PBCatalogItems copy: data.

PBDescription >> _elements: aKey
  ^ ((data at: aKey ifAbsent: [nil]) ifNil: [#()]) asArray collect: [:each | PBDescribedElement on: each].

PBDescription >> attributes  ^ self _elements: 'attributes'.
PBDescription >> roles  ^ self _elements: 'roles'.
PBDescription >> intents  ^ self _elements: 'intents'.
PBDescription >> constraints  ^ self _elements: 'constraints'.

PBDescription >> _named: aName in: aKey
  ^ (self _elements: aKey) detect: [:each | each name = aName] ifNone: [nil].

PBDescription >> attributeNamed: aName  ^ self _named: aName in: 'attributes'.
PBDescription >> roleNamed: aName  ^ self _named: aName in: 'roles'.
PBDescription >> intentNamed: aName  ^ self _named: aName in: 'intents'.

PBDescription >> typeName  ^ self at: 'type_name'.
PBDescription >> kind  ^ self at: 'kind'.
PBDescription >> meaning  ^ self at: 'meaning'.
PBDescription >> label  ^ self at: 'label'.
PBDescription >> provenance  ^ self at: 'provenance'.
PBDescription >> notes  ^ self at: 'notes'.
PBDescription >> migrations  ^ (self at: 'migrations') ifNil: [#()].

PBDescription >> printOn: aStream
  aStream nextPutAll: 'PBDescription('; print: (data at: 'type_name' ifAbsent: [nil]); nextPut: $).

"=== PBDescribedElement ======================================================================="

PBDescribedElement class >> new
  ^ PBUserError signal: 'PBDescribedElement new: a PBDescription answers its elements'.

PBDescribedElement class >> on: anElement
  ^ self basicNew _setData: anElement.

PBDescribedElement >> _setData: anElement
  "Runs once, on a fresh instance."
  data isNil ifFalse: [^ PBUserError signal: 'PBDescribedElement is immutable'].
  data := anElement.
  ^ self.

PBDescribedElement >> at: aKey
  ^ PBCatalogItems copy: (data at: aKey ifAbsent: [nil]).

PBDescribedElement >> asDictionary
  ^ PBCatalogItems copy: data.

PBDescribedElement >> name  ^ self at: 'name'.
PBDescribedElement >> kind  ^ self at: 'kind'.
PBDescribedElement >> unit  ^ self at: 'unit'.
PBDescribedElement >> provenance  ^ self at: 'provenance'.
PBDescribedElement >> meaning  ^ self at: 'meaning'.

"rc6's expression['ast']: the expression tree, nil for an element without an expression."
PBDescribedElement >> ast
  | expression |
  expression := data at: 'expression' ifAbsent: [nil].
  (expression isNil or: [(expression isKindOf: Dictionary) not]) ifTrue: [^ nil].
  ^ PBCatalogItems copy: (expression at: 'ast' ifAbsent: [nil]).

PBDescribedElement >> printOn: aStream
  aStream nextPutAll: 'PBDescribedElement('; print: (data at: 'name' ifAbsent: [nil]); nextPut: $).

"=== PBLineageMember (S3-L) ==================================================================="

PBLineageMember class >> new
  ^ PBUserError signal: 'PBLineageMember new: a model view answers lineages (lineageOf:)'.

PBLineageMember class >> view: aModelView data: aMember
  ^ self basicNew _setView: aModelView data: aMember.

PBLineageMember >> _setView: aModelView data: aMember
  "Runs once, on a fresh instance."
  view isNil ifFalse: [^ PBUserError signal: 'PBLineageMember is immutable'].
  view := aModelView.
  data := aMember.
  ^ self.

"The version of the handle aHandle in the view (nil when its cell is absent)."
PBLineageMember >> _versionOf: aHandle
  ^ view _reader versionOf: aHandle.

PBLineageMember >> entity  ^ self _versionOf: (data at: 'entity').
PBLineageMember >> start  ^ data at: 'start'.
PBLineageMember >> end  ^ data at: 'end'.
PBLineageMember >> predecessors  ^ (data at: 'predecessors') asArray collect: [:each | self _versionOf: each].
PBLineageMember >> successors  ^ (data at: 'successors') asArray collect: [:each | self _versionOf: each].

"rc6's data form: entity, start, end, predecessors and successors, each handle {'cell': name}."
PBLineageMember >> asDictionary
  | out cellOf |
  cellOf := [:aHandle | | d | d := PBItemMap new. d at: 'cell' put: aHandle name. d].
  out := PBItemMap new.
  out at: 'entity' put: (cellOf value: (data at: 'entity'));
    at: 'start' put: (data at: 'start');
    at: 'end' put: (data at: 'end');
    at: 'predecessors' put: ((data at: 'predecessors') asArray collect: cellOf);
    at: 'successors' put: ((data at: 'successors') asArray collect: cellOf).
  ^ out.

PBLineageMember >> printOn: aStream
  aStream nextPutAll: 'PBLineageMember('; nextPutAll: (data at: 'entity') name; nextPutAll: ', '; print: self start;
    nextPutAll: ' to '; print: self end; nextPut: $).

"=== PBBoundIntent (rc6 entities.py BoundIntent :742; P3-37) =================================="

PBBoundIntent class >> new
  ^ PBUserError signal: 'PBBoundIntent new: an entity version answers its intents by name'.

PBBoundIntent class >> version: anEntityVersion intent: aPBIntent
  ^ self basicNew _setVersion: anEntityVersion intent: aPBIntent.

PBBoundIntent >> _setVersion: anEntityVersion intent: aPBIntent
  "Runs once, on a fresh instance."
  version isNil ifFalse: [^ PBUserError signal: 'PBBoundIntent is immutable'].
  version := anEntityVersion.
  intent := aPBIntent.
  ^ self.

PBBoundIntent >> name  ^ intent name.
PBBoundIntent >> version  ^ version.
PBBoundIntent >> intent  ^ intent.

"The arguments of aPBCall bound to the intent's parameters, a Dictionary (PBIntent bind:, rc6's _arguments); a call
 that does not bind is PBValidationError with rc6's bind texts."
PBBoundIntent >> bind: aPBCall
  ^ intent bind: aPBCall.

"Binds aPBCall, then invokes the intent through the session the version was read by (rc6 BoundIntent.__call__,
 entities.py:742: _arguments, then session.invoke): PBSemanticSession >> invoke:on:with:, so a version a snapshot's
 session read is rc6's read-only PBUserError, and one a transaction's session read passes the write gate under
 #invoke with the features its type reaches (PBSemanticWriteGate, semgate.st), then runs it (intents.st; phase 5,
 Task 11). Called while an intent runs on this thread, it runs as an operation nested in the running one."
PBBoundIntent >> invoke: aPBCall
  self bind: aPBCall.
  ^ version _reader session invoke: intent name on: version with: aPBCall.

"An intent of no parameter run (aVersion confirm value): invoke: of the unary call."
PBBoundIntent >> value
  ^ self invoke: (PBCall selector: #value arguments: #()).

PBBoundIntent >> printOn: aStream
  aStream nextPutAll: 'PBBoundIntent('; print: intent name; nextPutAll: ' of '; print: version; nextPut: $).
