"EXPECT: ok 5"
"The end index and keyed-ends parts of a schema are values (values phases 1-3, Task 13c, decisions V-26 and V-30;
 this file kept its name from Task 10 fix round 1, when the parts were engine parts). PBSchema >> endIndexOf:end:
 and keyedEndsOf:attribute:role: (rc6's end_index and keyed_ends) answer the shared part itself, a PBEndIndex whose
 key and indexes are ValueSequences, and a ValueSequence of them; the engine names are gone. A caller that writes
 into them in a transaction it then aborts is refused with ModificationForbidden and reaches nothing: a later
 transaction's writer, over the same shared schema, answers the keys and index names a fresh build answers.
 A PBEndIndex is a value itself (Task 13c fix round 1, review probe p1): a reflective write into one of its fields
 (instVarNamed:put:, instVarAt:put:) is refused, and another session reads the field it was built with.
 The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under ../interop/out; it is left
 in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch tree space db t1 t2 s1 reader w2 tried ends info fresh |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/schema-ends-private.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].
 t1 := db newTransaction.
 reader := PBEntityReader on: t1 semanticSession.
 s1 := reader schema.
 c that: 'PBSchema answers the end index and keyed-ends parts by rc6''s public names; the engine names are gone'
   is: { s1 respondsTo: #endIndexOf:end:. s1 respondsTo: #keyedEndsOf:attribute:role:.
     s1 respondsTo: #_endIndexOf:end:. s1 respondsTo: #_keyedEndsOf:attribute:role: }
   equals: #(true true false false).
 "The review's probe, through the public selectors: each write is refused before it reaches a part."
 tried := OrderedCollection new.
 tried add: ([(s1 keyedEndsOf: 'acme.sales.Order' attribute: 'date' role: nil) at: 1 put: nil. 'reached']
   on: ModificationForbidden do: [:e | e return: 'refused']).
 tried add: ([(s1 endIndexOf: 'acme.catalog.Product' end: 'order_lines') key at: 2 put: 'tampered'. 'reached']
   on: ModificationForbidden do: [:e | e return: 'refused']).
 tried add: ([(s1 endIndexOf: 'acme.catalog.Product' end: 'order_lines') indexes first at: 1 put: 'by_tampered'.
     'reached'] on: ModificationForbidden do: [:e | e return: 'refused']).
 tried add: ([(s1 endIndexOf: 'acme.catalog.Product' end: 'order_lines') indexes add: nil. 'reached']
   on: ModificationForbidden do: [:e | e return: 'refused']).
 tried add: ([(s1 endIndexOf: 'acme.sales.Customer' end: 'orders') instVarNamed: 'ordered' put: true. 'reached']
   on: ModificationForbidden do: [:e | e return: 'refused']).
 tried add: ([(s1 endIndexOf: 'acme.sales.Customer' end: 'orders') instVarAt: 1 put: 'tampered'. 'reached']
   on: ModificationForbidden do: [:e | e return: 'refused']).
 t1 abort.
 c that: 'every write into a part is refused' is: tried asArray equals: #('refused' 'refused' 'refused' 'refused' 'refused' 'refused').
 c that: 'a PBEndIndex is a value: another session reads the fields it was built with'
   is: { ((PBEntityReader on: db newTransaction semanticSession) schema endIndexOf: 'acme.sales.Customer' end: 'orders') ordered.
     ((PBEntityReader on: db newTransaction semanticSession) schema endIndexOf: 'acme.sales.Customer' end: 'orders') owner.
     PBEndIndex isValueClass }
   equals: #(false 'acme.sales.Customer' true).
 t2 := db newTransaction.
 w2 := PBEntityWriter on: t2 semanticSession.
 ends := w2 _keyedEnds: 'acme.sales.Order' attribute: 'date' role: nil.
 info := w2 _endIndex: 'acme.catalog.Product' end: 'order_lines'.
 fresh := PBEndIndex schema: w2 schema owner: 'acme.catalog.Product' end: 'order_lines'
   element: (w2 schema element: 'acme.catalog.Product' name: 'order_lines').
 c that: 'a later transaction reads the same shared schema' is: w2 schema == s1 equals: true.
 c that: 'a later transaction''s writer answers the keyed ends, key and index names a fresh build answers'
   is: { ends size. ends first == info. info key. info indexes. info key class name. ends class name }
   equals: { 1. true. fresh key. fresh indexes. 'ValueSequence'. 'ValueSequence' }.
 t2 abort]
  ensure: [space close].
c report displayNl.
