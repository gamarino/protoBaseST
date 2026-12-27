"EXPECT: ok 81"
"Records with parents in memory and the C3 linearization over object parents (plan phase 2, Task 3;
 proto_db v2.0.0rc6 core/dbobject.py:100-124 and resolution.py:794-878; rc6 tests
 tests/unit/test_resolution.py and test_dbobject_parents.py, whose rows in registry_checklist.tsv name
 the checks below).

 PBObject withAll:parents: and withParents: build unsaved records whose parents are registry names
 (non-empty Strings) and parented atoms, none twice (an atom by its oid), checked with
 _checked_parents's texts; with: and withAll: keep the parents as they are (no parent is loaded);
 withParents: #() removes them. Saving a record with parents writes its key p (format 5; phase 5, Task 5); a record
 without parents saves the format-4 record it always did.

 PBResolution linearize:registry: answers the record, then the C3 order of its parents' nodes, each
 node once: the first record met for an oid in a left-to-right depth-first walk stands for that oid
 (R159; Review Focus 5: the second record of one oid is never read). No C3 order is PBValidationError,
 a cycle of stored records PBCorruptionError, each with Python's text naming the nodes as
 '<type name> <oid>' (the oid in its 36-character text). resolve:in:registry: reads the own attributes
 first (position 0), then the object nodes in order (position k, kind #own); a miss is kind #miss with
 nil value and nil position. An opaque atom parent gives its fields and its parents.

 Stored records are hand-built in a segment (_spaces.st, SpaceBuilder add:oidBytes:state:parents:)
 and read through a PBFileStorage, so their parents are stubs of that storage."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_spaces'.

PBObject subclass: #MethodNode.
MethodNode class >> typeName
  ^ 'tests.parents.MethodNode'.
"A domain method named parents, which predates DBObject parents."
MethodNode >> parents
  ^ #('domain').

PBObject subclass: #PropertyNode.
PropertyNode class >> typeName
  ^ 'tests.parents.PropertyNode'.
"A computed domain answer named parents."
PropertyNode >> parents
  ^ (self hasDefinedAttr: 'up') ifTrue: [{ self at: 'up' }] ifFalse: [#()].

"A storage double that keeps the payload of every record pushed to it."
Object subclass: #RecordingStorage instanceVariableNames: 'pushed'.
RecordingStorage class >> new
  ^ self basicNew setUp.
RecordingStorage >> setUp
  pushed := OrderedCollection new.
RecordingStorage >> pushed
  ^ pushed.
RecordingStorage >> pushAtom: anEnvelope
  pushed addLast: anEnvelope encode.
  ^ PBAtomPointer segment: (ByteArray withAll: ((1 to: 16) asArray collect: [:i | 7])) offset: 26 + pushed size.

| c lin res uuidText oidOf dc da db do r a b x y z text ok sb seg oid dir st load refD1 refD2 refB refC refO stubO
  offA offB refA refCycleB refCycleO cycleO refE refF refOp op opaque o2 legacyRef legacy based newer child other base
  storage keysOf rec mom dad kid node leaf up stored storedChild parentStub newer2 refChild refBase space legacyCheck |
c := Check new.
lin := [:record | PBResolution linearize: record registry: nil].
res := [:record :name | PBResolution resolve: name in: record registry: nil].
"The 36-character text of an oid, built here from its bytes (8-4-4-4-12 lowercase hexadecimal digits),
 so that a drift in how the resolution prints an oid is not hidden by a shared formatter."
uuidText := [:bytes | | h |
  h := bytes hex asLowercase.
  (h copyFrom: 1 to: 8) , '-' , (h copyFrom: 9 to: 12) , '-' , (h copyFrom: 13 to: 16) , '-'
    , (h copyFrom: 17 to: 20) , '-' , (h copyFrom: 21 to: 32)].
oidOf := [:n | ByteArray withAll: ((1 to: 16) asArray collect: [:i | n])].
keysOf := [:payload | (MessagePack decode: payload) keys asArray sorted: [:p :q | p <= q]].

"=== C3 over records in memory ==================================================================="

"A diamond: o(a, b), a(c), b(c)."
dc := PBObject withAll: { 'c' -> 'C'. 'shared' -> 'C' }.
da := PBObject withAll: { 'a' -> 'A' } parents: { dc }.
db := PBObject withAll: { 'b' -> 'B'. 'shared' -> 'B' } parents: { dc }.
do := PBObject withAll: { 'own' -> 'O' } parents: { da. db }.
c that: 'a diamond linearizes in C3 order, each node once' is: (lin value: do) equals: { do. da. db. dc }.
c that: 'the nodes are the records themselves' isTrue: ((lin value: do) at: 4) == dc.
r := res value: do value: 'own'.
c that: 'an own attribute is found at position 0' is: { r value. r position. r kind. r isMiss } equals: { 'O'. 0. #own. false }.
r := res value: do value: 'a'.
c that: 'a parent''s attribute is kind own at its node''s position' is: { r value. r position. r kind } equals: { 'A'. 1. #own }.
r := res value: do value: 'shared'.
c that: 'the first node in C3 order wins' is: { r value. r position. r kind } equals: { 'B'. 2. #own }.
r := res value: do value: 'c'.
c that: 'the last node' is: { r value. r position } equals: { 'C'. 3 }.
r := res value: do value: 'missing'.
c that: 'a miss is kind miss with nil value and nil position'
  is: { r value. r position. r kind. r isMiss. r module. r registryName } equals: { nil. nil. #miss. true. nil. nil }.

"resolve: validates no name, as resolution.resolve (checked in the rc6 venv: resolve(o, 'oid'), '_n', ''
 and a non-str are misses, and reach a registry name as any lookup does); resolveItem: is o[name]."
c that: 'resolve: answers a miss for a name no attribute can have'
  is: ({ 'oid'. 'context'. 'atom_pointer'. 'with_'. 'has_defined_attr'. '_n'. ''. '__class__'. 1. nil } collect: [:name |
    (res value: do value: name) isMiss]) equals: (Array new: 10 withAll: true).
c that: 'resolve: of such a name still reaches a registry name' signals: PBNotSupportedError containing: 'needs a registry'
  during: [res value: (PBObject withAll: { 'n' -> 1 } parents: { 'acme.Base' }) value: 'oid'].
ok := { ''. '_n'. '__class__'. 'oid'. 'context'. 'with_'. 'has_defined_attr' } collect: [:name |
  [PBResolution resolveItem: name in: do registry: nil. 'accepted'] on: PBValidationError do: [:e | e return: e messageText]].
c that: 'resolveItem: refuses what o[name] refuses, with proto_db''s texts'
  is: ok equals: { ''''' is not an attribute name'. '''_n'' is not an attribute name'. '''__class__'' is not an attribute name'.
    '''oid'' is part of the DBObject API, not an attribute name: read it as o.oid'.
    '''context'' is part of the DBObject API, not an attribute name: read it as o.context'.
    '''with_'' is part of the DBObject API, not an attribute name: read it as o.with_'.
    '''has_defined_attr'' is part of the DBObject API, not an attribute name: read it as o.has_defined_attr' }.
c that: 'resolveItem: refuses a name that is not a String (Python: TypeError)' signals: PBValidationError
  containing: 'DBObject attribute names are str, not' during: [PBResolution resolveItem: 1 in: do registry: nil].
c that: 'resolveItem: resolves a legacy-API name as a field, and an attribute name as resolve: does'
  is: { (PBResolution resolveItem: 'parents' in: do registry: nil) isMiss. (PBResolution resolveItem: 'shared' in: do registry: nil) value }
  equals: { true. 'B' }.
c that: 'a record without parents linearizes as itself' is: (lin value: dc) equals: { dc }.
r := res value: dc value: 'nothing'.
c that: 'a miss on a record without parents' isTrue: r isMiss.
r := (PBObject withAll: { 'inherited_none' -> nil }) .
r := res value: (PBObject withAll: #() parents: { r }) value: 'inherited_none'.
c that: 'an inherited nil is a hit, not a miss' is: { r value. r position. r kind } equals: { nil. 1. #own }.

"The classic C3 example (Python's MRO of the same classes)."
a := Dictionary new.
#('A' 'B' 'C' 'D' 'E') do: [:n | a at: n put: (PBObject withAll: { 'label' -> n })].
a at: 'K1' put: (PBObject withAll: { 'label' -> 'K1' } parents: { a at: 'A'. a at: 'B'. a at: 'C' }).
a at: 'K2' put: (PBObject withAll: { 'label' -> 'K2' } parents: { a at: 'D'. a at: 'B'. a at: 'E' }).
a at: 'K3' put: (PBObject withAll: { 'label' -> 'K3' } parents: { a at: 'D'. a at: 'A' }).
a at: 'Z' put: (PBObject withAll: { 'label' -> 'Z' } parents: { a at: 'K1'. a at: 'K2'. a at: 'K3' }).
c that: 'the classic C3 example orders as Python''s MRO'
  is: ((lin value: (a at: 'Z')) collect: [:n | n at: 'label']) equals: #('Z' 'K1' 'K2' 'K3' 'D' 'A' 'B' 'C' 'E').

"An inconsistent hierarchy: x(a, b) and y(b, a) under z."
a := PBObject withAll: { 'n' -> 'a' }.
b := PBObject withAll: { 'n' -> 'b' }.
x := PBObject withAll: { 'n' -> 'x' } parents: { a. b }.
y := PBObject withAll: { 'n' -> 'y' } parents: { b. a }.
z := PBObject withAll: { 'n' -> 'z' } parents: { x. y }.
text := [lin value: z. 'no error'] on: PBValidationError do: [:e | e return: e messageText].
c that: 'an inconsistent hierarchy is PBValidationError naming the candidate heads by type name and oid'
  is: text equals: 'Inconsistent parent hierarchy: no C3 linearization can order proto_db.core.dbobject.DBObject '
    , (uuidText value: a oid) , ', proto_db.core.dbobject.DBObject ' , (uuidText value: b oid).
c that: 'the oid is printed as Python''s str(uuid): 36 characters, lowercase'
  is: ((text copyFrom: 'Inconsistent parent hierarchy: no C3 linearization can order proto_db.core.dbobject.DBObject ' size + 1
    to: 'Inconsistent parent hierarchy: no C3 linearization can order proto_db.core.dbobject.DBObject ' size + 36)
    = (UUID fromBytes: a oid) printString) equals: true.
c that: 'a lookup past the own attributes meets the inconsistency' signals: PBValidationError
  containing: 'Inconsistent parent hierarchy' during: [res value: z value: 'missing'].
c that: 'an own attribute is found before any linearization' is: (res value: z value: 'n') value equals: 'z'.

"=== records with parents in memory =============================================================="

base := PBObject withAll: { 'kind' -> 'base' }.
child := PBObject withAll: { 'n' -> 1 } parents: { base. 'acme.sales.Order' }.
c that: 'withAll:parents: keeps the parents in order, as a PBTuple'
  is: { child parents class. child parents asArray } equals: { PBTuple. { base. 'acme.sales.Order' } }.
c that: 'the parents are no attribute' is: { child state keys. child hasDefinedAttr: 'parents' } equals: { #('n'). false }.
newer := child with: 'n' value: 2.
c that: 'with: keeps the parents' isTrue: (newer parents asArray first == base and: [(newer parents asArray at: 2) = 'acme.sales.Order']).
c that: 'with: answers a new record' is: { newer at: 'n'. newer = child. child at: 'n' } equals: { 2. false. 1 }.
other := child withParents: { 'x.Y'. 'x.Z' }.
c that: 'withParents: replaces them' is: { other parents asArray. other at: 'n'. other = child } equals: { #('x.Y' 'x.Z'). 1. false }.
c that: 'withParents: leaves the receiver unchanged' isTrue: child parents asArray first == base.
c that: 'withParents: #() removes them' is: (other withParents: #()) parents equals: nil.
c that: 'withAll:parents: with no parents is a record without parents' is: (PBObject withAll: { 'n' -> 1 } parents: #()) parents equals: nil.
c that: 'withAll:parents: accepts an OrderedCollection and keeps its order'
  is: (PBObject withAll: #() parents: (OrderedCollection withAll: { b. 'q.R'. a })) parents asArray equals: { b. 'q.R'. a }.
c that: 'withParents: accepts the parents of another record' is: (newer withParents: child parents) parents asArray equals: { base. 'acme.sales.Order' }.
c that: 'a subclass builds its records with parents too' is: (MethodNode withAll: { 'n' -> 1 } parents: { 'acme.Base' }) class equals: MethodNode.

"Refusals (dbobject.py _checked_parents)."
c that: 'an empty parent name' signals: PBValidationError containing: 'A parent registry name must be a non-empty str'
  during: [PBObject withAll: #() parents: { '' }].
ok := { 1. nil. 1.5. #[1 2]. { 'x.Y' }. PBList new. PBTuple withAll: #('x.Y') } collect: [:bad |
  [PBObject withAll: #() parents: { bad }. 'accepted'] on: PBValidationError do: [:e |
    e return: ((e messageText includesSubstring: 'A parent must be a DBObject or a registry name') ifTrue: ['refused'] ifFalse: [e messageText])]].
c that: 'a parent that is neither a non-empty String nor a parented atom is refused' is: ok equals: (Array new: 7 withAll: 'refused').
c that: 'withParents: refuses the same parents' signals: PBValidationError containing: 'A parent must be'
  during: [(PBObject withAll: { 'n' -> 1 }) withParents: { 7 }].
ok := { 'x.Y'. nil. 1. Dictionary new. a } collect: [:bad |
  [PBObject withAll: #() parents: bad. 'accepted'] on: PBValidationError do: [:e |
    e return: ((e messageText includesSubstring: 'parents must be a tuple of DBObjects and registry names') ifTrue: ['refused'] ifFalse: [e messageText])]].
c that: 'the parents are a sequence: a String, nil, a number, a Dictionary or a record is refused' is: ok equals: (Array new: 5 withAll: 'refused').
c that: 'a parent name holding a lone surrogate is refused' signals: PBValidationError containing: 'surrogate'
  during: [PBObject withAll: #() parents: { 'bad' , (String with: (Character value: 16rD800)) }].
ok := { { 'x.Y'. 'x.Y' }. { a. a }. { a. 'x.Y'. a } } collect: [:parents |
  [PBObject withAll: #() parents: parents. 'accepted'] on: PBValidationError do: [:e |
    e return: ((e messageText includesSubstring: 'appears more than once') ifTrue: ['refused'] ifFalse: [e messageText])]].
c that: 'a parent given twice is refused' is: ok equals: #('refused' 'refused' 'refused').
c that: 'the duplicate name is quoted as Python''s repr' signals: PBValidationError containing: 'The parent ''x.Y'' appears more than once'
  during: [(PBObject withAll: #()) withParents: { 'x.Y'. 'x.Y' }].
c that: 'distinct records and names are accepted' is: (PBObject withAll: #() parents: { a. b. 'x.Y'. 'x.Z' }) parents size equals: 4.
c that: 'the attributes are checked before the parents' signals: PBValidationError containing: '_x'
  during: [PBObject withAll: { '_x' -> 1 } parents: { '' }].
c that: 'a parents keyword is no field: a change naming parents is still refused' signals: PBValidationError containing: 'reserved'
  during: [PBObject withAll: { 'parents' -> { a } }].

"A parents keyword sets resolution parents: the fields are inherited, never set on the record."
mom := PBObject withAll: { 'surname' -> 'Smith'. 'birthdate' -> '1970' }.
dad := PBObject withAll: { 'surname' -> 'Jones' }.
kid := PBObject withAll: { 'name' -> 'Leo' } parents: { mom. dad }.
c that: 'parents set resolution parents: inherited, not own'
  is: { kid hasDefinedAttr: 'surname'. (res value: kid value: 'surname') value. (res value: kid value: 'surname') position.
    (res value: kid value: 'birthdate') value. (res value: kid value: 'parents') isMiss }
  equals: { false. 'Smith'. 1. '1970'. true }.

"Own only: the state, hasDefinedAttr:, at: and an index key path read the record's own attributes."
c that: 'the state and hasDefinedAttr: are own only'
  is: { do state keys. do hasDefinedAttr: 'a'. do hasDefinedAttr: 'own'. do at: 'a'. PBObject new state size }
  equals: { #('own'). false. true. nil. 0 }.
child := PBObject withAll: { 'y' -> 2 } parents: { PBObject withAll: { 'x' -> 1 } }.
c that: 'an index key path reads own attributes only'
  is: { ((PBKeySpec path: 'x') extract: child) == PBMissing default. (PBKeySpec path: 'y') extract: child.
    (PBKeySpec path: 'x') extract: child parents asArray first }
  equals: { true. 2. 1 }.

"=== the save ======================================================================================"

PBTypeRegistry register: MethodNode.
PBTypeRegistry register: PropertyNode.
storage := RecordingStorage new.
rec := PBObject withAll: { 'a' -> 1. 'b' -> 'x' } parents: #().
rec _saveInto: storage.
c that: 'a record built with no parents writes the format-4 record'
  is: storage pushed last equals: (PBAtomEnvelope tag: 19 oid: rec oid state: rec state) encode.
rec := (PBObject withAll: { 'a' -> 1. 'b' -> 'x' } parents: { 'acme.Base' }) withParents: #().
rec _saveInto: storage.
c that: 'a record whose parents were removed writes the format-4 record'
  is: { keysOf value: storage pushed last. storage pushed last }
  equals: { #('oid' 's' 't'). (PBAtomEnvelope tag: 19 oid: rec oid state: rec state) encode }.
storage := RecordingStorage new.
(PBObject withAll: { 'n' -> 1 } parents: { 'acme.Base' }) _saveInto: storage.
c that: 'saving a record with parents writes the format-5 record: the key p, last (phase 5, Task 5)'
  is: { storage pushed size. keysOf value: storage pushed last. ((MessagePack decodeOrdered: storage pushed last strictKeys: false) associations collect: [:a | a key]) asArray }
  equals: { 1. #('oid' 'p' 's' 't'). #('t' 'oid' 's' 'p') }.
storage := RecordingStorage new.
(PBObject withAll: { 'ref' -> (PBObject withAll: #() parents: { 'acme.Base' }) }) _saveInto: storage.
c that: 'a record holding a record with parents: the parented record first, then its holder, format 4'
  is: { storage pushed size. keysOf value: storage pushed first. keysOf value: storage pushed last }
  equals: { 2. #('oid' 'p' 's' 't'). #('oid' 's' 't') }.

"=== a subclass that defines its own parents method ==============================================="

node := MethodNode withAll: { 'a' -> 1 }.
newer := node with: 'a' value: 2.
c that: 'a subclass with a parents method: with: works and the method answers its domain value'
  is: { newer at: 'a'. newer parents } equals: { 2. #('domain') }.
storage := RecordingStorage new.
newer _saveInto: storage.
c that: 'a subclass with a parents method: its records stay format 4' is: (keysOf value: storage pushed last) equals: #('oid' 's' 't').
c that: 'a subclass with a parents method: the domain method is no resolution parent' is: (lin value: newer) equals: { newer }.
up := PBObject withAll: { 'n' -> 0 }.
leaf := PropertyNode withAll: { 'up' -> up. 'x' -> 0 }.
newer := leaf with: 'x' value: 1.
c that: 'a subclass computing parents: with: works and the computed answer stands' is: { newer parents. newer at: 'x' } equals: { { up }. 1 }.
storage := RecordingStorage new.
newer _saveInto: storage.
c that: 'a subclass computing parents: its records stay format 4' is: (keysOf value: storage pushed last) equals: #('oid' 's' 't').
node := (MethodNode withAll: { 'n' -> 1 } parents: { 'acme.Base' }) with: 'n' value: 2.
c that: 'real parents of such a subclass go through the private path'
  is: { node _persistedParents asArray. (node withParents: { 'acme.Other' }) _persistedParents asArray. node parents. (lin value: node) }
  equals: { #('acme.Base'). #('acme.Other'). #('domain'). { node. 'acme.Base' } }.
c that: 'saving such a subclass with real parents writes them, never the domain method''s answer'
  is: [| rs | rs := RecordingStorage new. (node withParents: { 'acme.Other' }) _saveInto: rs.
    (PBAtomEnvelope decode: rs pushed last expecting: (PBAtom _tagOf: node)) parents asArray] value
  equals: #('acme.Other').

"=== stored records: R159, a cycle, an opaque parent, legacy fields =============================="

seg := ByteArray fromHex: '5eed00000000400080000000000070aa'.
sb := SpaceBuilder segment: seg.
refD1 := sb add: 19 oidBytes: (oidOf value: 16rd1) state: { 'who' -> 'd1'. 'only1' -> 1 } parents: #().
refD2 := sb add: 19 oidBytes: (oidOf value: 16rd1) state: { 'who' -> 'd2'. 'only2' -> 2 } parents: #().
refB := sb add: 19 oidBytes: (oidOf value: 16rb0) state: { 'b' -> 1 } parents: { refD1 }.
refC := sb add: 19 oidBytes: (oidOf value: 16rc0) state: { 'c' -> 1 } parents: { refD2 }.
refO := sb add: 19 oidBytes: (oidOf value: 16r0a) state: #() parents: { refB. refC }.
"A cycle: A's parent is B, written after it (its offset computed ahead), and B's is A."
offA := sb nextOffset.
offB := offA.
3 timesRepeat: [offB := offA + (sb recordSizeOf: (sb payloadOf: 19 oidBytes: (oidOf value: 16raa) state: { 'a' -> 1 }
  parents: { sb refAt: offB tag: 19 }))].
refA := sb add: 19 oidBytes: (oidOf value: 16raa) state: { 'a' -> 1 } parents: { sb refAt: offB tag: 19 }.
refCycleB := sb add: 19 oidBytes: (oidOf value: 16rbb) state: { 'b' -> 1 } parents: { refA }.
refCycleO := sb add: 19 oidBytes: (oidOf value: 16rcc) state: { 'own' -> 1 } parents: { refA }.
"An opaque parent (a type with no class here) whose own parent is a DBObject."
refE := sb add: 19 oidBytes: (oidOf value: 16re0) state: { 'deep' -> 'from dbobject' } parents: #().
refF := sb add: 'polyglot.st.Order' oidBytes: (oidOf value: 16rf0) state: { 'st_field' -> 7 } parents: { refE }.
refOp := sb add: 19 oidBytes: (oidOf value: 16r0b) state: #() parents: { refF }.
"A format-4 record with fields named parents and with_parents."
legacyRef := sb add: 19 oidBytes: (oidOf value: 16r1e) state: { 'name' -> 'a'. 'parents' -> 'old'. 'with_parents' -> (PBTuple withAll: #(1 2)) } parents: #().
"A record whose parent is stored, and a MethodNode record holding a parents field."
refBase := sb add: 19 oidBytes: (oidOf value: 16r5b) state: { 'kind' -> 'base' } parents: #().
refChild := sb add: 19 oidBytes: (oidOf value: 16r5c) state: { 'n' -> 1 } parents: { refBase. 'x.Y' }.
stored := sb add: 'tests.parents.MethodNode' oidBytes: (oidOf value: 16r2e) state: { 'n' -> 1. 'parents' -> 'old' } parents: #().
dir := FileSystem temp / ('pbst-resolution-objects-' , Smalltalk pid printString).
dir deleteAll.
sb writeTo: dir root: refO.
st := PBFileStorage path: dir.
load := [:ref | PBTypeRegistry unloadedAtomFor: ref tag at: ref pointer storage: st].

c that: 'the cycle''s forward reference was computed right' is: refCycleB pointer offset equals: offB.

"Review Focus 5: two records of one oid are one node, the first met in the walk; the second is never read."
stubO := load value: refO.
c that: 'two records of one oid are one node, the first met (R159)'
  is: ((lin value: stubO) collect: [:n | n pointer]) equals: { refO pointer. refB pointer. refC pointer. refD1 pointer }.
r := res value: stubO value: 'who'.
c that: 'the first record''s fields are read, at its position' is: { r value. r position. r kind } equals: { 'd1'. 3. #own }.
c that: 'the second record''s fields are never read' isTrue: (res value: stubO value: 'only2') isMiss.
"A stub and the loaded record of one oid: the loaded one met first wins whatever was loaded."
b := load value: refB.
x := load value: refC.
y := x parents asArray first.
c that: 'the second record of the oid is loaded beforehand' is: (y at: 'only2') equals: 2.
o2 := PBObject withAll: #() parents: { b. x }.
c that: 'a stub met first stands for the oid, the loaded record met second is dropped'
  is: { (res value: o2 value: 'who') value. (res value: o2 value: 'only2') isMiss. (lin value: o2) size } equals: { 'd1'. true. 4 }.
o2 := PBObject withAll: #() parents: { x. b }.
c that: 'in the other order the loaded record stands for it'
  is: { (res value: o2 value: 'who') value. (res value: o2 value: 'only2') value. (res value: o2 value: 'only1') isMiss. (lin value: o2) last == y }
  equals: { 'd2'. 2. true. true }.
c that: 'two records of one oid are one parent: given twice' signals: PBValidationError containing: 'more than once'
  during: [PBObject withAll: #() parents: { load value: refD1. load value: refD2 }].

"A stored parent cycle."
cycleO := load value: refCycleO.
text := [lin value: cycleO. 'no error'] on: PBCorruptionError do: [:e | e return: e messageText].
c that: 'a stored parent cycle is PBCorruptionError naming the stored objects of the cycle'
  is: text equals: 'A parent cycle among the stored objects proto_db.core.dbobject.DBObject ' , (uuidText value: (oidOf value: 16raa))
    , ', proto_db.core.dbobject.DBObject ' , (uuidText value: (oidOf value: 16rbb)) , ': an object is its own ancestor'.
c that: 'an own attribute of a record over a cycle is still found' is: (res value: cycleO value: 'own') value equals: 1.
c that: 'a lookup past it meets the cycle' signals: PBCorruptionError containing: 'its own ancestor'
  during: [res value: cycleO value: 'missing'].

"An opaque parent."
op := load value: refOp.
opaque := (lin value: op) at: 2.
c that: 'an opaque atom parent is a node, and its own parent too'
  is: { opaque class. opaque typeName. ((lin value: op) at: 3) pointer. (lin value: op) size } equals: { PBOpaqueAtom. 'polyglot.st.Order'. refE pointer. 3 }.
c that: 'an opaque parent contributes its fields, and its parent its own'
  is: { (res value: op value: 'st_field') value. (res value: op value: 'st_field') position. (res value: op value: 'deep') value.
    (res value: op value: 'deep') position. (res value: op value: 'missing') isMiss }
  equals: { 7. 1. 'from dbobject'. 2. true }.

"Legacy fields (R157): read own and inherited; carried by with: and withParents:."
legacy := load value: legacyRef.
c that: 'a legacy field is read and inherited like any field'
  is: { (res value: legacy value: 'parents') value. (res value: legacy value: 'parents') position.
    (res value: (PBObject withAll: #() parents: { legacy }) value: 'parents') value. legacy parents }
  equals: { 'old'. 0. 'old'. nil }.
newer := legacy with: 'x' value: 1.
c that: 'with: keeps the legacy fields, last' is: { newer state keys. newer at: 'parents' } equals: { #('name' 'x' 'parents' 'with_parents'). 'old' }.
based := legacy withParents: { 'acme.Base' }.
c that: 'withParents: keeps the legacy fields'
  is: { based state keys. based at: 'parents'. (based at: 'with_parents') asArray. based parents asArray. (res value: based value: 'parents') position }
  equals: { #('name' 'parents' 'with_parents'). 'old'. #(1 2). #('acme.Base'). 0 }.
c that: 'the format-4 rewrite of a legacy record still writes its fields' is: (keysOf value: (PBAtomEnvelope tag: 19 oid: newer oid state: newer state) encode) equals: #('oid' 's' 't').
"Into the storage it was loaded from: a new version of a stored atom belongs to that storage, and another one
 refuses it first (rc6 _save_atom, decision P4-34)."
c that: 'saving a legacy record with parents writes it (format 5)' is: ((based _saveInto: st) isKindOf: PBAtomPointer) equals: true.
c that: 'a subclass defining parents still refuses a stored parents field' signals: PBCorruptionError containing: 'parents'
  during: [(load value: stored) at: 'n'].

"with: on a loaded record with parents does not load them."
storedChild := load value: refChild.
c that: 'the loaded record reads its field' is: (storedChild at: 'n') equals: 1.
parentStub := storedChild parents asArray first.
c that: 'its stored parent is a stub, not loaded' is: parentStub isLoaded equals: false.
newer := storedChild with: 'n' value: 3.
c that: 'with: does not load a stored parent' is: { parentStub isLoaded. newer parents asArray first == parentStub. newer at: 'n' } equals: { false. true. 3 }.
newer2 := newer withParents: newer parents.
c that: 'withParents: checks the parents given (it may load them)' is: (newer2 parents asArray at: 2) equals: 'x.Y'.
c that: 'a stored parent is resolved through' is: (res value: storedChild value: 'kind') value equals: 'base'.

st close.
dir deleteAll.

"Legacy fields through a commit, the atom cache and a reopened space, beside withParents:."
dir := FileSystem temp / ('pbst-resolution-legacy-' , Smalltalk pid printString).
dir deleteAll.
st := PBFileStorage path: dir pathString.
legacyRef := st pushAtom: (PBAtomEnvelope tag: 19 oid: (oidOf value: 16r1e)
  state: (PBFrozenDict withAssociations: { 'name' -> 'a'. 'parents' -> 'old'. 'with_parents' -> (PBTuple withAll: #(1 2)) })).
space := PBObjectSpace storage: st.
[(space newDatabase: 'db') run: [:tr | | old |
  old := PBTypeRegistry unloadedAtomFor: 19 at: legacyRef storage: st.
  tr setRootObject: 'old' value: old.
  tr setRootObject: 'newer' value: (old with: 'x' value: 1)].
 legacyCheck := [:aSpace | (aSpace openDatabase: 'db') run: [:tr | | o n |
   o := tr getRootObject: 'old'. n := tr getRootObject: 'newer'.
   { o state keys. o at: 'parents'. (o at: 'with_parents') asArray. n state keys. n at: 'parents'. n at: 'x'.
     (o withParents: { 'acme.Base' }) state keys }]].
 c that: 'legacy fields read through the atom cache'
   is: (legacyCheck value: space)
   equals: { #('name' 'parents' 'with_parents'). 'old'. #(1 2). #('name' 'x' 'parents' 'with_parents'). 'old'. 1. #('name' 'parents' 'with_parents') }]
  ensure: [space close].
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
[c that: 'legacy fields read again after the space is reopened'
   is: (legacyCheck value: space)
   equals: { #('name' 'parents' 'with_parents'). 'old'. #(1 2). #('name' 'x' 'parents' 'with_parents'). 'old'. 1. #('name' 'parents' 'with_parents') }]
  ensure: [space close].
dir deleteAll.
c report displayNl.
