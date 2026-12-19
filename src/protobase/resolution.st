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
  PBResolution resolveItem: aName in: aRecord registry: aRegistryOrNil
        the item form o[name]: aName checked as an attribute name first, then
        resolve:in:registry:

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

Registry names are nodes too. With no registry a name node has no parents and
a lookup that reaches it is PBNotSupportedError (resolution.py:512-519); the
parents and the extensions of a name under a registry (Registry.parents_of,
the chains, positions {k. j}) arrive with plan Task 5: until then a lookup or a
walk that needs them under a registry is PBNotSupportedError.

No linearization is cached (docs/not-done.md): each call walks the parents.

PBResolved is the answer of resolve:in:registry:, immutable:

  value         the definition found (nil for a miss)
  position      0 (own), k (the node k of the linearization), {k. j} (the
                extension j of the registry name at k, Task 5), nil for a miss
  kind          #own, #data, #method (Task 5) or #miss
  module        the module of the extension found (nil otherwise)
  registryName  the registry name of the extension found (nil otherwise)
  isMiss        whether nothing defines the name"

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/records'.
Import from: 'uuid'.

Object subclass: #PBResolved instanceVariableNames: 'value position kind module registryName'.

"A definition found: aValue at aPosition, of the kind aSymbol, from the extension of aModule for
 aRegistryName (both nil for an own attribute)."
PBResolved class >> value: aValue position: aPosition kind: aSymbol module: aModule registryName: aRegistryName
  ^ self basicNew _setValue: aValue position: aPosition kind: aSymbol module: aModule registryName: aRegistryName.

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

PBResolved >> value
  ^ value.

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
  aStream nextPutAll: 'PBResolved('; print: kind; nextPutAll: ' at '; print: position; nextPutAll: ': '; print: value; nextPut: $).

"=== PBResolution ==============================================================="

Object subclass: #PBResolution.

"The names of the DBObject API that o[name] refuses (proto_db _API_NAMES, in their Smalltalk
 form: the names every atom reserves and DBObject's behaviour names); parents and with_parents are
 read as fields (R157)."
PBResolution class >> apiNames
  ^ #('oid' 'atom_pointer' 'context' 'with_' 'has_defined_attr').

"aRecord, then the C3 order of the nodes of its parents (records, opaque atoms, registry names),
 each node once."
PBResolution class >> linearize: aRecord registry: aRegistryOrNil
  | parents |
  parents := self _parentsOf: aRecord.
  parents isEmpty ifTrue: [^ { aRecord }].
  ^ { aRecord } , (self _compute: parents registry: aRegistryOrNil).

"The first definition of aName along the linearization of aRecord (a PBResolved)."
PBResolution class >> resolve: aName in: aRecord registry: aRegistryOrNil
  | found parents nodes |
  found := self _probe: aRecord name: aName.
  found == self _absent ifFalse: [
    ^ PBResolved value: found position: 0 kind: #own module: nil registryName: nil].
  parents := self _parentsOf: aRecord.
  parents isEmpty ifTrue: [^ PBResolved miss].
  nodes := self _compute: parents registry: aRegistryOrNil.
  1 to: nodes size do: [:k |
    | node |
    node := nodes at: k.
    (node isString and: [node isSymbol not])
      ifTrue: [self _chainOf: node registry: aRegistryOrNil]
      ifFalse: [
        found := self _probe: node name: aName.
        found == self _absent ifFalse: [
          ^ PBResolved value: found position: k kind: #own module: nil registryName: nil]]].
  ^ PBResolved miss.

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

"The parents of the node aNode in a walk under aRegistryOrNil (resolution.py _children)."
PBResolution class >> _childrenOf: aNode registry: aRegistryOrNil
  (aNode isString and: [aNode isSymbol not]) ifFalse: [^ self _parentsOf: aNode].
  aRegistryOrNil isNil ifTrue: [^ #()].
  ^ PBNotSupportedError signal: 'PBResolution: the parents of registry name ' , (PBCodec repr: aNode)
    , ' under a registry: resolution through a registry is not implemented yet (plan phase 2, Task 5)'.

"The extensions of the registry name aName a lookup reached (resolution.py _chain)."
PBResolution class >> _chainOf: aName registry: aRegistryOrNil
  aRegistryOrNil isNil ifTrue: [
    ^ PBNotSupportedError signal: 'registry name ' , (PBCodec repr: aName)
      , ' needs a registry: the database of the resolving transaction or reader lists no modules, or none is current'].
  ^ PBNotSupportedError signal: 'PBResolution: the extensions of registry name ' , (PBCodec repr: aName)
    , ': resolution through a registry is not implemented yet (plan phase 2, Task 5)'.

"The key that identifies a node (resolution.py _node_key): a registry name itself, an atom its oid."
PBResolution class >> _keyOf: aNode
  (aNode isString and: [aNode isSymbol not]) ifTrue: [^ aNode].
  ^ aNode oid.

"The C3 linearization of aParents, an Array of nodes, computed by an iterative depth-first walk
 (resolution.py _compute): the nodes after the record itself. A frame of the walk is
 { key. its children. the next child's index. the keys of the children met so far }; the key of the
 root frame is nil."
PBResolution class >> _compute: aParents registry: aRegistryOrNil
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
            stack addLast: { key. self _childrenOf: child registry: aRegistryOrNil. 0. OrderedCollection new }]]]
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
