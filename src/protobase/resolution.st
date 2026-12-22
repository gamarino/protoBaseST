"-- resolution.st: PBResolution and PBResolved, the resolution over parents --

proto_db v2.0.0rc6 resolution.py (spec section 5), the read side: a record's
parents are records (PBObject and its subclasses), opaque atoms (their fields,
no behaviour) and registry names (Strings); resolution looks a name up along
the record's linearization.

  PBResolution linearize: aRecord registry: aRegistryOrNil
        an Array: aRecord, then the C3 order of its parents' nodes, each node
        once (resolution.py linearize, _compute, c3_merge)
  PBResolution resolve: aName in: aRecord registry: aRegistryOrNil
        a PBResolved: the first definition of aName, the record's own
        attributes first (position 0), then the nodes of the linearization in
        order (position k for the node k, kind #own), or a miss
  PBResolution resolve: aName in: aRecord registryFrom: aBlock [implicit: aContextOrNil]
  PBResolution linearize: aRecord registryFrom: aBlock
        the same, aBlock asked for the registry only when the lookup needs it
        (registryFor:from:, resolution.py _entry_and_registry): the object
        view's form (extensions.st, decision P2-2)
  PBResolution resolveItem: aName in: aRecord registry: aRegistryOrNil
        the item form o[name]: aName checked as an attribute name first, then
        resolve:in:registry:
  PBResolution resolve: aName in: aRecord registry: aRegistry after: aChainLink
        the core of inherited (the super send) (resolution.py super_proxy, SuperProxy._find): the
        first definition of aName from the position after aChainLink, the
        running extension: (k, position + 1), k the index of its registry name
  PBResolution includes: aName in: aRecord registry: aRegistry after: aChainLink
        name in a super proxy (SuperProxy.__contains__): whether the walk above
        finds a definition; false for a name that is not an attribute name
  PBResolution invoke: aResolved on: aReceiver call: aPBCall
        a definition at work: a method's block run with aReceiver and aPBCall;
        a data default, an attribute or a miss answered to a call without
        arguments; PBValidationError for a call with arguments to anything but
        a method

The linearization is computed by an iterative depth-first walk over the
parents (never a recursion), left to right; a node is identified by its key,
a registry name by itself and a record or an opaque atom by its oid: the first
node met for a key stands for it, and another record of the same oid (a stub
and the loaded record, or two versions) is never read (R159). Each node's own
linearization is merged with C3; no C3 order is PBValidationError
'Inconsistent parent hierarchy: no C3 linearization can order <nodes>'. A walk
that meets a node on its own path is a cycle: of stored records,
PBCorruptionError 'A parent cycle among the stored objects <nodes>: an object
is its own ancestor'; of registry names only, PBValidationError. A record is
described in those texts as '<type name> <oid>', the oid in its 36-character
text (Python's str(uuid)); a registry name as 'registry name <repr>'.

resolve:in:registry: validates nothing, as proto_db's resolution.resolve: a
name that cannot be an attribute (not a String, starting with _, oid,
atom_pointer, context) is defined by no object node (_own_probe and
_probe_node answer absent), so the walk misses, or meets a registry name as any
other lookup does. resolveItem:in:registry: is the item form o[name]
(dbobject.py _item_kind), the entry point of a view: aName must be a String
that is not empty, does not start with _ and is not a name of the DBObject API
(oid, atom_pointer, context, with_, has_defined_attr), else PBValidationError
with proto_db's texts (a non-String is PBValidationError where Python raises
TypeError: docs/deviations.md); parents and with_parents are read as fields
(legacy fields, R157). The own attributes are read without computing the
linearization, so a record over an inconsistent hierarchy or a cycle still
answers them. An opaque atom node contributes its fields only.

Registry names are nodes too (resolution.py:20-37, :798-801). Under a registry
(a PBRegistry) a name node's parents are PBRegistry parentsOf: (the union of its
extensions' parents, then base last, R204) and it contributes its chain
(PBRegistry chainOf:, newest first): the extension j of the chain of the name at
index k of the linearization is the position {k. j}, walked in the order 0, 1,
..., {k. 0}, {k. 1}, ..., k + 1, ... (resolution.py:104-110, :424-448). A data
default is answered as it is (kind #data), a method as its block (kind #method,
run by invoke:on:call:, which binds the receiver: Python's types.MethodType). A
name no module extends is an empty node: no definition, base as its only parent
(none in a registry without base), and the lookup goes on past it, so a misspelt
name is silent here (PBRegistry unknownNames: lists it). With no registry a name
node has no parents and a lookup that reaches it is PBNotSupportedError
(resolution.py:512-519); an own attribute and a hit before the name node never
are.

The core of inherited (PBObjectView >> inherited, the spelling's super send), resolve:in:registry:after:,
refuses with PBUserError, its texts starting 'inherited from <qualname> (registry name ..., module ...)', in
super_proxy's order: no registry; a chain link whose extension aRegistry does
not hold (found by module, qualname and definitions, as Python finds it by its
code object; its position is aRegistry's, which may differ from the link's); a
linearization that does not contain the link's registry name. A nil or other
non-PBChainLink argument is PBValidationError. Python's _check_python_members
(resolution.py:640) has no counterpart: the view has no application members, and
PBRegistry >> shadowedNames lists the definitions it understands (decision P2-19). Then aName must be an attribute name (SuperProxy._find): a
non-String is PBValidationError 'attribute names are str, not <class>' (Python:
TypeError), an empty name, one starting with _ and oid, atom_pointer, context are
PBValidationError '<repr> is not an attribute name' (Python's
ProtoAttributeNameError, a ProtoValidationError). The walk then starts at
(k, its position in aRegistry + 1): the older extensions of the same name first, then the
following nodes; past the end of every chain it is a miss (R150, R170).

A descriptor of S1-D (a definition of kind #descriptor, declarations.st) is
resolved statically (resolution.py _walk and _bound, descriptors.py value): a
Field's answer is its default; a Field that states none answers
PBResolution undeclared, and the walk passes it over to the next definition
(an older module's default, R150), the hit staying at the first such Field's
position when nothing after it answers (value nil); an end (Relation, Role,
RelationTo) answers nil; a computed attribute or an aggregate is a hit of kind
#descriptor whose value is computed when read, for the record the lookup
started from (phase 3, Tasks 7 and 12b; decision P3-20, which ends P2-15): its
expression is evaluated (absent reads as nil), an attribute the record does not
hold read through the registry, and a cell its path or its members reach read
through the PBReadContext the lookup was made with (resolve:in:registry:implicit:
and resolve:in:registryFrom:implicit:; without one, reaching a cell is rc6's
PBUserError 'pass a reader that reads cells'); a computed value defined in
Python is refused (P3-4). An intent is a method definition: running it through a view is
refused (declarations.st PBIntent).

No linearization is cached (decision P2-17, docs/not-done.md): each call walks
the parents, which changes no answer.

PBResolved is the answer of resolve:in:registry:, immutable:

  value         the definition found (nil for a miss); for a descriptor its
                resolved value (a computed one evaluated or refused, above)
  position      0 (own), k (the node k of the linearization), {k. j} (the
                extension j of the registry name at k), nil for a miss
  kind          #own, #data, #method, #descriptor or #miss
  descriptor    the descriptor of a #descriptor hit (nil otherwise)
  module        the module of the extension found (nil otherwise)
  registryName  the registry name of the extension found (nil otherwise)
  isMiss        whether nothing defines the name"

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/records'.
Import from: 'uuid'.

Object subclass: #PBResolved instanceVariableNames: 'value position kind module registryName descriptor record registry implicit'.

"A definition found: aValue at aPosition, of the kind aSymbol, from the extension of aModule for
 aRegistryName (both nil for an own attribute)."
PBResolved class >> value: aValue position: aPosition kind: aSymbol module: aModule registryName: aRegistryName
  ^ self basicNew _setValue: aValue position: aPosition kind: aSymbol module: aModule registryName: aRegistryName.

"A hit of the descriptor aDescriptor (kind #descriptor) whose resolved value is aValue (ignored for a descriptor
 that evaluates: its value is computed for aRecord under aRegistry when read, or refused)."
PBResolved class >> descriptor: aDescriptor value: aValue position: aPosition module: aModule registryName: aRegistryName record: aRecord registry: aRegistry
  ^ self descriptor: aDescriptor value: aValue position: aPosition module: aModule registryName: aRegistryName
    record: aRecord registry: aRegistry implicit: nil.

"As descriptor:value:position:module:registryName:record:registry:, the lookup made with the implicit parents
 aBlockOrNil (resolve:in:registry:implicit:): a computed value is evaluated with them."
PBResolved class >> descriptor: aDescriptor value: aValue position: aPosition module: aModule registryName: aRegistryName record: aRecord registry: aRegistry implicit: aBlockOrNil
  ^ (self basicNew _setValue: aValue position: aPosition kind: #descriptor module: aModule registryName: aRegistryName)
    _setDescriptor: aDescriptor record: aRecord registry: aRegistry implicit: aBlockOrNil.

"A miss: nothing along the linearization defines the name."
PBResolved class >> miss
  ^ self basicNew _setValue: nil position: nil kind: #miss module: nil registryName: nil.

PBResolved >> _setValue: aValue position: aPosition kind: aSymbol module: aModule registryName: aRegistryName
  "Runs once, on a fresh instance."
  kind isNil ifFalse: [^ PBUserError signal: 'PBResolved is immutable'].
  value := aValue.
  position := aPosition.
  kind := aSymbol.
  module := aModule.
  registryName := aRegistryName.
  ^ self.

PBResolved >> _setDescriptor: aDescriptor record: aRecord registry: aRegistry implicit: aBlockOrNil
  "Runs once, on the fresh instance descriptor:value:position:module:registryName:record:registry:implicit: built."
  descriptor isNil ifFalse: [^ PBUserError signal: 'PBResolved is immutable'].
  descriptor := aDescriptor.
  record := aRecord.
  registry := aRegistry.
  implicit := aBlockOrNil.
  ^ self.

"The definition found. A computed descriptor's value is computed for the record the lookup started from, as the
 user-facing read answers it (descriptors.py resolve: absent is nil), with the lookup's implicit parents and
 cells (a PBReadContext; decision P3-20); one defined in Python is refused (P3-4)."
PBResolved >> value
  (descriptor notNil and: [descriptor evaluates]) ifTrue: [
    | found |
    found := descriptor valueFor: record registryName: registryName registry: registry implicit: implicit running: #().
    ^ found == PBMissing default ifTrue: [nil] ifFalse: [found]].
  ^ value.

"The descriptor of a #descriptor hit, nil otherwise."
PBResolved >> descriptor
  ^ descriptor.

PBResolved >> position
  ^ position.

PBResolved >> kind
  ^ kind.

PBResolved >> module
  ^ module.

PBResolved >> registryName
  ^ registryName.

PBResolved >> isMiss
  ^ kind == #miss.

PBResolved >> printOn: aStream
  aStream nextPutAll: 'PBResolved('; print: kind; nextPutAll: ' at '; print: position; nextPutAll: ': '.
  descriptor isNil ifTrue: [aStream print: value] ifFalse: [aStream print: descriptor].
  aStream nextPut: $).

"=== PBResolution ==============================================================="

"resolution.py UNDECLARED: what a descriptor answers when it states no value for the receiver. One instance,
 PBUndeclared default, made when this module loads. It is an object of its own, never a Symbol: protoST makes a
 short String identical to the Symbol of the same characters, so a Symbol here would take a declaration's default
 'undeclared' for no default (Task 7 fix round 2)."
Object subclass: #PBUndeclared classVariableNames: 'Default'.

PBUndeclared class >> _initializeDefault
  Default isNil ifTrue: [Default := self basicNew].
  ^ Default.

PBUndeclared class >> default
  ^ Default.

"The singleton: there is never a second instance."
PBUndeclared class >> new
  ^ Default.

PBUndeclared >> printOn: aStream
  aStream nextPutAll: 'PBResolution undeclared'.

PBUndeclared _initializeDefault.

"=== PBReadContext (phase 3, Task 12b; decision P3-20) ==========================================

What a resolution reads with beyond the record: the implicit parents of an object node (resolution.py _parents_of)
and the version whose cells a computed value's expression reads (rc6's reader: the snapshot or transaction the read
runs in, resolution.set_reader, read by descriptors.py RegistryReader.cell). It stands where the implicit block
of resolve:in:registry:implicit: goes: it answers value: as that block does.

  PBReadContext implicit: aBlockOrNil source: aReaderOrNil
      aBlockOrNil answers the implicit parents of a node (nil for none); aReaderOrNil answers getMutable: (a
      PBSnapshot or a PBTransaction), or is nil, and then an expression that reaches an identity handle is refused
      as rc6 refuses it without a reader ('pass a reader that reads cells')
  aContext value: aNode       the implicit parents of aNode, or nil
  aContext cells              an object answering at:ifAbsent: from a cell name to its record (the source's
                              getMutable:), or nil without a source: what PBExpressionReader cells: takes
  PBReadContext cellsOf: aContextOrBlockOrNil
      the cells of a PBReadContext, nil for an implicit block or nil
  PBReadContext implicit: aBlockOrNil source: aReaderOrNil periods: aPeriodsOrNil, aContext periods,
  PBReadContext periodsOf: aContextOrBlockOrNil
      the same read under the periods of a query (a PBPeriods, nil for none; plan Task 14a fix round 1): what
      a computed value evaluated through the context reads is kept by them, as rc6's reading_periods keeps it
  PBReadContext implicit: aBlockOrNil source: aReaderOrNil periods: aPeriodsOrNil migrated: aSchemaOrNil,
  aContext migrated, PBReadContext migratedOf: aContextOrBlockOrNil
      the same read inside a semantic operation (plan Task 22): aSchemaOrNil (a PBSchema) is rc6's migrated-names
      hook (resolution.reading_migrated(schema.python_read), installed by the session's reads): a name a
      migration moved, which a record does not hold, is read under its storage key (or, for an alias, as its
      current name) before the registry's definitions, and a retired name is refused (decision D78)
Nothing is cached: each cell is read from the source when the expression reaches it."
Object subclass: #PBReadContext instanceVariableNames: 'implicit source periods migrated'.

PBReadContext class >> implicit: aBlockOrNil source: aReaderOrNil
  ^ self basicNew _setImplicit: aBlockOrNil source: aReaderOrNil.

"The same, read under aPeriodsOrNil (a PBPeriods: the periods of the query the read runs in, rc6's reading_periods
 context variable; plan Task 14a fix round 1): a computed value or aggregate evaluated through it keeps only the
 records whose period holds, and computes the maintained aggregates the query recomputes."
PBReadContext class >> implicit: aBlockOrNil source: aReaderOrNil periods: aPeriodsOrNil
  ^ (self basicNew _setImplicit: aBlockOrNil source: aReaderOrNil) _setPeriods: aPeriodsOrNil.

PBReadContext >> _setPeriods: aPeriodsOrNil
  "Runs once, on a fresh instance, after _setImplicit:source:."
  periods isNil ifFalse: [^ PBUserError signal: 'PBReadContext is immutable'].
  periods := aPeriodsOrNil.
  ^ self.

PBReadContext >> periods
  ^ periods.

"The same, read inside a semantic operation whose schema is aSchemaOrNil (rc6's migrated-names hook,
 resolution.reading_migrated(schema.python_read); plan Task 22): PBResolution expressionValueOf: reads a name a
 migration moved under its storage key before the registry's definitions."
PBReadContext class >> implicit: aBlockOrNil source: aReaderOrNil periods: aPeriodsOrNil migrated: aSchemaOrNil
  ^ ((self basicNew _setImplicit: aBlockOrNil source: aReaderOrNil) _setPeriods: aPeriodsOrNil)
    _setMigrated: aSchemaOrNil.

PBReadContext >> _setMigrated: aSchemaOrNil
  "Runs once, on a fresh instance, after _setImplicit:source: and _setPeriods:."
  migrated isNil ifFalse: [^ PBUserError signal: 'PBReadContext is immutable'].
  migrated := aSchemaOrNil.
  ^ self.

"The schema whose migrated names the read honours (a PBSchema), nil outside a semantic operation."
PBReadContext >> migrated
  ^ migrated.

"The migrated-names schema of a PBReadContext, nil for an implicit block or nil."
PBReadContext class >> migratedOf: aContextOrBlockOrNil
  (aContextOrBlockOrNil isClassObject not and: [aContextOrBlockOrNil isKindOf: PBReadContext]) ifFalse: [^ nil].
  ^ aContextOrBlockOrNil migrated.

"The periods of a PBReadContext, nil for an implicit block or nil."
PBReadContext class >> periodsOf: aContextOrBlockOrNil
  (aContextOrBlockOrNil isClassObject not and: [aContextOrBlockOrNil isKindOf: PBReadContext]) ifFalse: [^ nil].
  ^ aContextOrBlockOrNil periods.

PBReadContext >> _setImplicit: aBlockOrNil source: aReaderOrNil
  "Runs once, on a fresh instance."
  (implicit notNil or: [source notNil]) ifTrue: [^ PBUserError signal: 'PBReadContext is immutable'].
  implicit := aBlockOrNil.
  source := aReaderOrNil.
  ^ self.

PBReadContext >> value: aNode
  ^ implicit isNil ifTrue: [nil] ifFalse: [implicit value: aNode].

PBReadContext >> source
  ^ source.

PBReadContext >> cells
  ^ source isNil ifTrue: [nil] ifFalse: [self].

"The record of the cell aName in the source, aBlock's value when there is no such cell."
PBReadContext >> at: aName ifAbsent: aBlock
  | found |
  found := source getMutable: aName.
  ^ found isNil ifTrue: [aBlock value] ifFalse: [found].

PBReadContext class >> cellsOf: aContextOrBlockOrNil
  (aContextOrBlockOrNil isClassObject not and: [aContextOrBlockOrNil isKindOf: PBReadContext]) ifFalse: [^ nil].
  ^ aContextOrBlockOrNil cells.

PBReadContext >> printOn: aStream
  aStream nextPutAll: 'PBReadContext('; print: source; nextPut: $).

Object subclass: #PBResolution.

"What a descriptor answers when it states no value for the receiver (a Field without a default): the lookup
 passes it over (resolution.py UNDECLARED). PBUndeclared default, which no declaration can spell."
PBResolution class >> undeclared
  ^ PBUndeclared default.

"What an expression evaluated for a computed attribute reads for the attribute aName that aRecord does not hold
 (descriptors.py RegistryReader.default, preflight F15): the first definition along aRecord's linearization under
 aRegistryOrNil that gives a value: an object parent's attribute or a data default as it is, a Field's default (a
 Field without one is passed over), an end's nil, a computed attribute's value (computed, aRunning holding the
 computed attributes being evaluated, so a cycle is refused); a method or a miss is absent (PBMissing default)."
PBResolution class >> expressionValueOf: aName in: aRecord registry: aRegistryOrNil running: aRunning
  ^ self expressionValueOf: aName in: aRecord registry: aRegistryOrNil implicit: nil running: aRunning.

"As expressionValueOf:in:registry:running:, the linearization taken with the implicit parents aBlockOrNil
 (resolve:in:registry:implicit:). The walk starts past aRecord's own attributes, as rc6's RegistryReader.default
 walks resolution.definitions: an expression reads aRecord's own value itself, before it asks for a default, and
 a maintained aggregate it recomputes at a query's date (D109) must not answer the value aRecord stores (plan
 Task 14b fix round 1)."
PBResolution class >> expressionValueOf: aName in: aRecord registry: aRegistryOrNil implicit: aBlockOrNil running: aRunning
  | resolved migrated |
  migrated := self _migratedRead: aName in: aRecord registry: aRegistryOrNil context: aBlockOrNil.
  migrated == self _absent ifFalse: [^ migrated].
  resolved := self _definitionOf: aName in: aRecord registry: aRegistryOrNil implicit: aBlockOrNil.
  (resolved kind == #own or: [resolved kind == #data]) ifTrue: [^ resolved value].
  resolved kind == #descriptor ifFalse: [^ PBMissing default].
  resolved descriptor evaluates ifTrue: [
    ^ resolved descriptor valueFor: aRecord registryName: resolved registryName registry: aRegistryOrNil
      implicit: aBlockOrNil running: aRunning].
  "_walk:record:... has passed over every Field without a default and gone on to the next definition, as rc6's
   loop does (descriptors.py:281-284); a Field without a default is answered only when no later definition gives
   a value, which rc6 answers MISSING (the computed vector read-empty-is_open: res_label's state ahead of
   res_model's default, tests/unit/descriptor_resolution.st)."
  ^ (resolved descriptor valueFor: aRecord) == self undeclared
    ifTrue: [PBMissing default]
    ifFalse: [resolved value].

"What the migrated-names hook of aContextOrNil reads as aRecord's aName, which aRecord does not hold
 (resolution.migrated_read with entities.py Schema.python_read, which descriptors.py RegistryReader.default consults
 first; decision D78; plan Task 22): the value under the element's storage key; for an alias whose record holds
 nothing under that key, the current name read as rc6's getattr(record, current) reads it (the record's own
 attribute, the hook again, then the user-facing value of the registry's first definition); _absent (rc6's
 UNMOVED) outside a semantic operation, for a name no migration moved, or when the record holds nothing under the
 key of its current name. A retired name is refused (PBSchema moved:name:)."
PBResolution class >> _migratedRead: aName in: aRecord registry: aRegistryOrNil context: aContextOrNil
  | schema moved found current |
  schema := PBReadContext migratedOf: aContextOrNil.
  schema isNil ifTrue: [^ self _absent].
  moved := schema moved: (PBMigrations typeNameOf: aRecord) name: aName.
  moved isNil ifTrue: [^ self _absent].
  found := PBExpressionEvaluator storedStep: aRecord name: moved last.
  found == PBMissing default ifFalse: [^ found].
  current := moved first.
  current = aName ifTrue: [^ self _absent].
  found := self _probe: aRecord name: current.
  found == self _absent ifFalse: [^ found].
  found := self _migratedRead: current in: aRecord registry: aRegistryOrNil context: aContextOrNil.
  found == self _absent ifFalse: [^ found].
  ^ (self _definitionOf: current in: aRecord registry: aRegistryOrNil implicit: aContextOrNil) value.

"The names of the DBObject API that o[name] refuses (proto_db _API_NAMES, in their Smalltalk
 form: the names every atom reserves and DBObject's behaviour names); parents and with_parents are
 read as fields (R157)."
PBResolution class >> apiNames
  ^ #('oid' 'atom_pointer' 'context' 'with_' 'has_defined_attr').

"aRecord, then the C3 order of the nodes of its parents (records, opaque atoms, registry names),
 each node once."
PBResolution class >> linearize: aRecord registry: aRegistryOrNil
  ^ self linearize: aRecord registry: aRegistryOrNil implicit: nil.

"As linearize:registry:, each object node's parents followed by its implicit parents (resolve:in:registry:implicit:)."
PBResolution class >> linearize: aRecord registry: aRegistryOrNil implicit: aBlockOrNil
  | parents |
  parents := self _parentsOf: aRecord implicit: aBlockOrNil.
  parents isEmpty ifTrue: [^ { aRecord }].
  ^ { aRecord } , (self _compute: parents registry: aRegistryOrNil implicit: aBlockOrNil).

"The first definition of aName along the linearization of aRecord (a PBResolved)."
PBResolution class >> resolve: aName in: aRecord registry: aRegistryOrNil
  ^ self resolve: aName in: aRecord registry: aRegistryOrNil implicit: nil.

"As resolve:in:registry:, with implicit parents (rc6 resolution.py _parents_of, :585-599; decision P3-19):
 aBlockOrNil, given an object node of the walk (the record or a parent atom), answers the registry names the
 node's type adds after its persisted parents (an Array), or nil for none; a name the persisted parents
 already list is not added again. A semantic session gives the records of its catalog's types their type
 name (a code type), or their type name and its supertypes (a data type, D110): PBEntityReader. nil is
 resolve:in:registry:."
PBResolution class >> resolve: aName in: aRecord registry: aRegistryOrNil implicit: aBlockOrNil
  | found |
  found := self _probe: aRecord name: aName.
  found == self _absent ifFalse: [
    ^ PBResolved value: found position: 0 kind: #own module: nil registryName: nil].
  ^ self _definitionOf: aName in: aRecord registry: aRegistryOrNil implicit: aBlockOrNil.

"The first definition of aName along the linearization of aRecord past aRecord's own attributes (rc6's
 resolution.definitions, which starts at the parents): what resolve:in:registry:implicit: answers when aRecord
 holds no aName itself."
PBResolution class >> _definitionOf: aName in: aRecord registry: aRegistryOrNil implicit: aBlockOrNil
  | parents |
  parents := self _parentsOf: aRecord implicit: aBlockOrNil.
  parents isEmpty ifTrue: [^ PBResolved miss].
  ^ self _walk: (self _compute: parents registry: aRegistryOrNil implicit: aBlockOrNil) record: aRecord name: aName
    registry: aRegistryOrNil implicit: aBlockOrNil start: 1 extension: 0.

"As resolve:in:registry:, the registry asked for only when the lookup needs it (resolution.py resolve and
 _entry_and_registry): an own attribute needs none, and registryFor:from: decides for the rest."
PBResolution class >> resolve: aName in: aRecord registryFrom: aBlock
  ^ self resolve: aName in: aRecord registryFrom: aBlock implicit: nil.

"As resolve:in:registryFrom:, the lookup made with aContextOrNil (resolve:in:registry:implicit:; a PBReadContext
 gives a computed value the cells it reads)."
PBResolution class >> resolve: aName in: aRecord registryFrom: aBlock implicit: aContextOrNil
  (self _probe: aRecord name: aName) == self _absent ifFalse: [
    ^ self resolve: aName in: aRecord registry: nil].
  ^ self resolve: aName in: aRecord registry: (self registryFor: aRecord from: aBlock implicit: aContextOrNil)
    implicit: aContextOrNil.

"As linearize:registry:, the registry asked for only when the linearization needs it."
PBResolution class >> linearize: aRecord registryFrom: aBlock
  ^ self linearize: aRecord registry: (self registryFor: aRecord from: aBlock).

"The registry a lookup past the own attributes of aRecord needs (resolution.py _entry_and_registry): nil
 when aRecord has no parents, or when no parent is a registry name and the linearization computed without
 a registry holds none (a linearization without a name node is the same under every registry); aBlock's
 value otherwise. Computing that linearization may refuse an inconsistent hierarchy or a cycle, as
 Python's does."
PBResolution class >> registryFor: aRecord from: aBlock
  ^ self registryFor: aRecord from: aBlock implicit: nil.

"As registryFor:from:, the parents taken with the implicit parents aContextOrNil (_parentsOf:implicit:): a record
 whose type is its implicit parent, a registry name, needs the registry (phase 3, Task 20; decision P3-46)."
PBResolution class >> registryFor: aRecord from: aBlock implicit: aContextOrNil
  | parents |
  parents := self _parentsOf: aRecord implicit: aContextOrNil.
  parents isEmpty ifTrue: [^ nil].
  ((parents anySatisfy: [:each | self _isName: each]) or: [
    (self _compute: parents registry: nil implicit: aContextOrNil) anySatisfy: [:each | self _isName: each]])
    ifFalse: [^ nil].
  ^ aBlock value.

"The super-send core (resolution.py super_proxy and SuperProxy._find): the first definition of aName in
 the linearization of aRecord from the position after the running extension aChainLink: (k, its
 position in aRegistry + 1), k the index of its registry name; a miss past the end (R150, R170). The
 running extension is found in aRegistry by module, qualname and definitions (_runningLink:in:), as
 Python finds it by its code object in the current registry, so a link taken from another registry that
 holds the same extension at another position is accepted and its position here is used."
PBResolution class >> resolve: aName in: aRecord registry: aRegistry after: aChainLink
  ^ self resolve: aName in: aRecord registry: aRegistry after: aChainLink implicit: nil.

"As resolve:in:registry:after:, the linearization taken with the implicit parents aContextOrNil
 (resolve:in:registry:implicit:): the lookup inherited makes in a method run on an entity version's record, whose
 type is the record's implicit parent (phase 3, Task 20; decision P3-46)."
PBResolution class >> resolve: aName in: aRecord registry: aRegistry after: aChainLink implicit: aContextOrNil
  | start |
  start := self _superStart: aRecord registry: aRegistry after: aChainLink implicit: aContextOrNil.
  self _checkAttributeName: aName.
  "resolution.py:640 runs _check_python_members here; the view has no application members, and the
   definitions it understands are listed by PBRegistry >> shadowedNames (decision P2-19)."
  ^ self _walk: (start at: 1) record: aRecord name: aName registry: aRegistry implicit: aContextOrNil
    start: (start at: 2) extension: (start at: 3).

"name in proxy (SuperProxy.__contains__, resolution.py:677-681): whether a definition of aName is found
 from the position after the running extension aChainLink (a descriptor passed over counts, as its position
 is answered). The refusals of the running extension and of the linearization are signalled, as Python's
 _super() raises them before the proxy exists; a name that is not an attribute name, and a
 PBValidationError of the walk or of the value it finds (a descriptor's refusal: a computed attribute whose
 evaluation is refused, as a cycle is), answer false, as Python catches TypeError and ProtoValidationError around
 _find, whose walk computes the value."
PBResolution class >> includes: aName in: aRecord registry: aRegistry after: aChainLink
  ^ self includes: aName in: aRecord registry: aRegistry after: aChainLink implicit: nil.

"As includes:in:registry:after:, with the implicit parents aContextOrNil (resolve:in:registry:after:implicit:)."
PBResolution class >> includes: aName in: aRecord registry: aRegistry after: aChainLink implicit: aContextOrNil
  | start |
  start := self _superStart: aRecord registry: aRegistry after: aChainLink implicit: aContextOrNil.
  ^ [| hit |
    self _checkAttributeName: aName.
    hit := self _walk: (start at: 1) record: aRecord name: aName registry: aRegistry implicit: aContextOrNil
      start: (start at: 2) extension: (start at: 3).
    "Python's _walk computes the value it finds (a computed attribute is evaluated there), so a refusal of
     the evaluation answers false; PBResolved computes it when asked, so it is asked here (phase 3, Task 8).
     An evaluation this port cannot do (a Python-defined computed, P3-4) is PBNotSupportedError: rc6 evaluates
     it and finds the name, so the name is found."
    hit isMiss ifFalse: [[hit value] on: PBNotSupportedError do: [:e | e return: nil]].
    hit isMiss not]
    on: PBValidationError do: [:e | e return: false].

"{ the linearization of aRecord without the record. the index of the running extension's registry name in
 it. the position after the running extension in that name's chain }: where a super send starts
 (resolution.py super_proxy, :604-641), with its refusals."
PBResolution class >> _superStart: aRecord registry: aRegistry after: aChainLink implicit: aContextOrNil
  | where parents nodes k running |
  (aChainLink isKindOf: PBChainLink) ifFalse: [
    ^ PBValidationError signal: 'inherited needs the PBChainLink of the running extension, not '
      , aChainLink printString].
  where := (aChainLink qualname isString ifTrue: [aChainLink qualname] ifFalse: [aChainLink qualname printString])
    , ' (registry name ' , (PBCodec repr: aChainLink registryName)
    , ', module ' , (PBCodec repr: aChainLink module) , ')'.
  aRegistry isNil ifTrue: [
    ^ PBUserError signal: 'inherited from ' , where , ' with no registry current'].
  running := self _runningLink: aChainLink in: aRegistry.
  running isNil ifTrue: [
    ^ PBUserError signal: 'inherited from ' , where , ', an extension bound under another registry: the current registry '
      , (PBCodec _pyRepr: (PBTuple withAll: aRegistry key)) , ' does not contain it'].
  parents := self _parentsOf: aRecord implicit: aContextOrNil.
  nodes := parents isEmpty ifTrue: [#()] ifFalse: [self _compute: parents registry: aRegistry implicit: aContextOrNil].
  k := (1 to: nodes size) detect: [:i | (self _isName: (nodes at: i)) and: [(nodes at: i) = aChainLink registryName]] ifNone: [nil].
  k isNil ifTrue: [
    ^ PBUserError signal: 'inherited from ' , where , ': the linearization of ' , aRecord printString
      , ' does not contain ' , (PBCodec repr: aChainLink registryName)].
  ^ { nodes. k. running position + 1 }.

"The extension of aRegistry that aChainLink stands for: the link of the same registry name declared by
 the same module with the same qualname and definitions (registry.extension_of_code finds it by its code
 object), or nil. Two such links in one chain cannot be told apart; the newest is answered."
PBResolution class >> _runningLink: aChainLink in: aRegistry
  ^ (aRegistry chainOf: aChainLink registryName) detect: [:link |
      link module = aChainLink module and: [link qualname = aChainLink qualname
        and: [link definitions = aChainLink definitions]]]
    ifNone: [nil].

"A definition at work: a method's block run with aReceiver and aPBCall (Python binds the function to the
 receiver, types.MethodType); a data default, an attribute and a miss (nil, R150) answered to a call without
 arguments, as reading o.name does. A call with arguments to anything but a method is PBValidationError
 (Python: TypeError, calling a value that is not callable)."
PBResolution class >> invoke: aResolved on: aReceiver call: aPBCall
  aResolved kind == #method ifTrue: [^ aResolved value value: aReceiver value: aPBCall].
  aPBCall arguments isEmpty ifTrue: [^ aResolved value].
  aResolved isMiss ifTrue: [
    ^ PBValidationError signal: (PBCodec repr: aPBCall selector asString) , ' cannot be called with arguments: nothing defines it for '
      , aReceiver printString].
  ^ PBValidationError signal: (PBCodec repr: aPBCall selector asString) , ' is not a method: it is '
    , (aResolved kind == #descriptor ifTrue: ['a descriptor'] ifFalse: ['data']) , ' (found at '
    , (self _positionText: aResolved position) , ') and cannot be called with arguments'.

"A position as Python prints it: 0, k or (k, j)."
PBResolution class >> _positionText: aPosition
  aPosition isArray ifFalse: [^ aPosition printString].
  ^ '(' , (aPosition at: 1) printString , ', ' , (aPosition at: 2) printString , ')'.

"The first definition of aName in aNodes (a linearization of aRecord without the record itself) at or after
 the position (aStart, anExtension): anExtension applies to the node aStart only, and only when it is a
 registry name (resolution.py _walk). A descriptor that answers undeclared is passed over; when nothing after
 it answers, the hit is the first such descriptor, at its position, with the value nil."
PBResolution class >> _walk: aNodes record: aRecord name: aName registry: aRegistryOrNil implicit: aBlockOrNil start: aStart extension: anExtension
  | passed |
  passed := nil.
  aStart to: aNodes size do: [:k |
    | node found |
    node := aNodes at: k.
    (self _isName: node)
      ifTrue: [
        | chain |
        chain := self _chainOf: node registry: aRegistryOrNil.
        (k = aStart ifTrue: [anExtension] ifFalse: [0]) to: chain size - 1 do: [:j |
          | link definition |
          link := chain at: j + 1.
          definition := link definitionNamed: aName.
          definition isNil ifFalse: [
            definition kind == #descriptor
              ifTrue: [
                | descriptor resolved |
                descriptor := definition value.
                resolved := descriptor evaluates ifTrue: [nil] ifFalse: [descriptor valueFor: aRecord].
                resolved == self undeclared
                  ifTrue: [
                    passed isNil ifTrue: [
                      passed := PBResolved descriptor: descriptor value: nil position: { k. j }
                        module: link module registryName: link registryName record: aRecord registry: aRegistryOrNil
                        implicit: aBlockOrNil]]
                  ifFalse: [
                    ^ PBResolved descriptor: descriptor value: resolved position: { k. j }
                      module: link module registryName: link registryName record: aRecord registry: aRegistryOrNil
                      implicit: aBlockOrNil]]
              ifFalse: [
                ^ PBResolved value: definition value position: { k. j } kind: definition kind
                  module: link module registryName: link registryName]]]]
      ifFalse: [
        found := self _probe: node name: aName.
        found == self _absent ifFalse: [
          ^ PBResolved value: found position: k kind: #own module: nil registryName: nil]]].
  ^ passed isNil ifTrue: [PBResolved miss] ifFalse: [passed].

"aName, when a super send may look it up (SuperProxy._find, resolution.py:660-664); PBValidationError
 otherwise."
PBResolution class >> _checkAttributeName: aName
  (aName isString and: [aName isSymbol not]) ifFalse: [
    ^ PBValidationError signal: 'attribute names are str, not ' , aName class name].
  (aName isEmpty or: [aName first = $_ or: [#('oid' 'atom_pointer' 'context') includes: aName]]) ifTrue: [
    ^ PBValidationError signal: (PBCodec repr: aName) , ' is not an attribute name'].
  ^ aName.

"Whether aNode is a registry name (a String, never a Symbol)."
PBResolution class >> _isName: aNode
  ^ aNode isString and: [aNode isSymbol not].

"The item form o[name] (dbobject.py __getitem__): aName checked as an attribute name, then resolved."
PBResolution class >> resolveItem: aName in: aRecord registry: aRegistryOrNil
  self _checkItemName: aName.
  ^ self resolve: aName in: aRecord registry: aRegistryOrNil.

"aName, when o[name] reads it; PBValidationError with proto_db's texts (dbobject.py _item_kind)
 otherwise."
PBResolution class >> _checkItemName: aName
  (aName isString and: [aName isSymbol not]) ifFalse: [
    ^ PBValidationError signal: 'DBObject attribute names are str, not ' , aName class name].
  (aName isEmpty or: [aName first = $_]) ifTrue: [
    ^ PBValidationError signal: (PBCodec repr: aName) , ' is not an attribute name'].
  (self apiNames includes: aName) ifTrue: [
    ^ PBValidationError signal: (PBCodec repr: aName) , ' is part of the DBObject API, not an attribute name: read it as o.' , aName].
  ^ aName.

"The marker of an absent definition (a definition may be nil)."
PBResolution class >> _absent
  ^ PBResolution.

"The own definition of aName in the object node aNode, or _absent: its persisted attribute (an
 opaque atom's field: never its absent-field answer); _absent for a name no node may define."
PBResolution class >> _probe: aNode name: aName
  (self _isProbeName: aName) ifFalse: [^ self _absent].
  ^ aNode _stateAt: aName ifAbsent: [self _absent].

"Whether an object node may define aName (dbobject.py _own_probe, resolution.py _probe_node): a String
 that does not start with _ and is not oid, atom_pointer or context (atom.py RESERVED_NAMES)."
PBResolution class >> _isProbeName: aName
  (aName isString and: [aName isSymbol not]) ifFalse: [^ false].
  aName isEmpty ifTrue: [^ true].
  ^ aName first ~= $_ and: [(#('oid' 'atom_pointer' 'context') includes: aName) not].

"The parents of a node, as an Array (empty for none): a record's or an opaque atom's persisted
 parents (never what a class answers as parents); a registry name's are the registry's."
PBResolution class >> _parentsOf: aNode
  | parents |
  parents := aNode _persistedParents.
  parents isNil ifTrue: [^ #()].
  ^ parents asArray.

"The parents of the object node aNode, then the registry names aBlockOrNil answers for it that they do not
 already list (resolution.py _parents_of); its persisted parents alone when aBlockOrNil is nil or answers nil."
PBResolution class >> _parentsOf: aNode implicit: aBlockOrNil
  | parents added |
  parents := self _parentsOf: aNode.
  aBlockOrNil isNil ifTrue: [^ parents].
  added := aBlockOrNil value: aNode.
  added isNil ifTrue: [^ parents].
  ^ parents , (added reject: [:each | parents anySatisfy: [:p | (self _isName: p) and: [p = each]]]) asArray.

"The parents of the node aNode in a walk under aRegistryOrNil (resolution.py _children): a registry
 name's are the registry's (none without one), an object node's its persisted parents, then its implicit
 parents (aBlockOrNil, nil for none; _parentsOf:implicit:)."
PBResolution class >> _childrenOf: aNode registry: aRegistryOrNil implicit: aBlockOrNil
  (self _isName: aNode) ifFalse: [^ self _parentsOf: aNode implicit: aBlockOrNil].
  aRegistryOrNil isNil ifTrue: [^ #()].
  ^ aRegistryOrNil parentsOf: aNode.

"The extensions of the registry name aName a lookup reached, newest first (resolution.py _chain): empty
 for a name no module extends (an empty node); PBNotSupportedError with no registry."
PBResolution class >> _chainOf: aName registry: aRegistryOrNil
  aRegistryOrNil isNil ifTrue: [
    ^ PBNotSupportedError signal: 'registry name ' , (PBCodec repr: aName)
      , ' needs a registry: the database of the resolving transaction or reader lists no modules, or none is current'].
  ^ aRegistryOrNil chainOf: aName.

"The key that identifies a node (resolution.py _node_key): a registry name itself, an atom its oid."
PBResolution class >> _keyOf: aNode
  (aNode isString and: [aNode isSymbol not]) ifTrue: [^ aNode].
  ^ aNode oid.

"The C3 linearization of aParents, an Array of nodes, computed by an iterative depth-first walk
 (resolution.py _compute): the nodes after the record itself. A frame of the walk is
 { key. its children. the next child's index. the keys of the children met so far }; the key of the
 root frame is nil."
PBResolution class >> _compute: aParents registry: aRegistryOrNil
  ^ self _compute: aParents registry: aRegistryOrNil implicit: nil.

"As _compute:registry:, each object node's implicit parents (aBlockOrNil) after its persisted ones."
PBResolution class >> _compute: aParents registry: aRegistryOrNil implicit: aBlockOrNil
  | reps lin onPath stack |
  reps := Dictionary new.
  lin := Dictionary new.
  onPath := Dictionary new.
  stack := OrderedCollection new.
  stack addLast: { nil. aParents. 0. OrderedCollection new }.
  [true] whileTrue: [
    | frame kids i kidKeys merged |
    frame := stack last.
    kids := frame at: 2.
    i := frame at: 3.
    kidKeys := frame at: 4.
    i < kids size
      ifTrue: [
        | child key |
        frame at: 3 put: i + 1.
        child := kids at: i + 1.
        key := self _keyOf: child.
        "A node listed twice by one parent is one child; a node already linearized is not walked again."
        (kidKeys includes: key) ifFalse: [
          kidKeys addLast: key.
          (lin includesKey: key) ifFalse: [
            (onPath includesKey: key) ifTrue: [
              ^ self _cycle: ((stack copyFrom: (onPath at: key) to: stack size) collect: [:each | each at: 1]) reps: reps].
            reps at: key put: child.
            onPath at: key put: stack size + 1.
            stack addLast: { key. self _childrenOf: child registry: aRegistryOrNil implicit: aBlockOrNil. 0. OrderedCollection new }]]]
      ifFalse: [
        stack removeLast.
        merged := self _merge: ((kidKeys collect: [:each | lin at: each]) asArray , { kidKeys asArray }) reps: reps.
        stack isEmpty ifTrue: [^ (merged collect: [:each | reps at: each]) asArray].
        onPath removeKey: (frame at: 1).
        lin at: (frame at: 1) put: { frame at: 1 } , merged]].
  ^ nil.

"The C3 merge of aSequences, Arrays of node keys, each with its own head first (resolution.py
 c3_merge): repeatedly the first head that is in no other sequence's tail. PBValidationError naming
 the distinct heads when none is."
PBResolution class >> _merge: aSequences reps: aDictionary
  | seqs out |
  seqs := (aSequences reject: [:each | each isEmpty]) collect: [:each | OrderedCollection withAll: each].
  out := OrderedCollection new.
  [true] whileTrue: [
    | head |
    seqs := seqs reject: [:each | each isEmpty].
    seqs isEmpty ifTrue: [^ out asArray].
    head := nil.
    seqs do: [:seq |
      head isNil ifTrue: [
        (seqs anySatisfy: [:other | (other allButFirst) includes: seq first]) ifFalse: [head := seq first]]].
    head isNil ifTrue: [
      | heads |
      heads := OrderedCollection new.
      seqs do: [:seq | (heads includes: seq first) ifFalse: [heads addLast: seq first]].
      ^ PBValidationError signal: 'Inconsistent parent hierarchy: no C3 linearization can order '
        , (self _describeAll: heads reps: aDictionary)].
    out addLast: head.
    seqs do: [:seq | seq first = head ifTrue: [seq removeFirst]]].
  ^ nil.

"A cycle through the nodes of aKeys (resolution.py _cycle)."
PBResolution class >> _cycle: aKeys reps: aDictionary
  | names |
  names := self _describeAll: aKeys reps: aDictionary.
  (aKeys allSatisfy: [:each | each isString]) ifTrue: [
    ^ PBValidationError signal: 'Registry names that are their own ancestors: ' , names].
  ^ PBCorruptionError signal: 'A parent cycle among the stored objects ' , names , ': an object is its own ancestor'.

PBResolution class >> _describeAll: aKeys reps: aDictionary
  | out |
  out := WriteStream on: String new.
  aKeys doWithIndex: [:key :i |
    i > 1 ifTrue: [out nextPutAll: ', '].
    out nextPutAll: (self _describe: key reps: aDictionary)].
  ^ out contents.

"A node in an error text (resolution.py _describe): 'registry name <repr>', or '<type name> <oid>'."
PBResolution class >> _describe: aKey reps: aDictionary
  | node |
  aKey isString ifTrue: [^ 'registry name ' , (PBCodec repr: aKey)].
  node := aDictionary at: aKey.
  ^ ((node isKindOf: PBOpaqueAtom) ifTrue: [node typeName] ifFalse: [node class typeName])
    , ' ' , (UUID fromBytes: aKey) printString.
