"EXPECT: ok 4"
"The end index and keyed-ends parts of a schema are engine parts (values phases 1-3, Task 10 fix round 1, decision
 V-26): PBSchema >> _endIndexOf:end: and _keyedEndsOf:attribute:role: answer the shared part itself (a PBEndIndex
 whose key and indexes are Arrays, an Array of them), so no public selector of PBSchema or PBEntityReader answers
 them. A caller that tries the public names in a transaction it then aborts reaches nothing: a later transaction's
 writer, over the same shared schema, answers the keys and index names a fresh build answers.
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
 c that: 'no public selector of PBSchema or PBEntityReader answers the end index or keyed-ends parts'
   is: { s1 respondsTo: #endIndexOf:end:. s1 respondsTo: #keyedEndsOf:attribute:role:.
     reader respondsTo: #endIndexOf:end:. reader respondsTo: #keyedEndsOf:attribute:role:.
     s1 respondsTo: #_endIndexOf:end:. s1 respondsTo: #_keyedEndsOf:attribute:role: }
   equals: #(false false false false true true).
 "The review's probe, through public selectors: each mutation attempt is refused before it reaches a part."
 tried := OrderedCollection new.
 tried add: ([(s1 keyedEndsOf: 'acme.sales.Order' attribute: 'date' role: nil) at: 1 put: nil. 'reached']
   on: MessageNotUnderstood do: [:e | e return: 'refused']).
 tried add: ([(s1 endIndexOf: 'acme.catalog.Product' end: 'order_lines') key at: 2 put: 'tampered'. 'reached']
   on: MessageNotUnderstood do: [:e | e return: 'refused']).
 tried add: ([(s1 endIndexOf: 'acme.catalog.Product' end: 'order_lines') indexes first at: 1 put: 'by_tampered'.
     'reached'] on: MessageNotUnderstood do: [:e | e return: 'refused']).
 t1 abort.
 c that: 'the public names refuse every mutation attempt' is: tried asArray equals: #('refused' 'refused' 'refused').
 t2 := db newTransaction.
 w2 := PBEntityWriter on: t2 semanticSession.
 ends := w2 _keyedEnds: 'acme.sales.Order' attribute: 'date' role: nil.
 info := w2 _endIndex: 'acme.catalog.Product' end: 'order_lines'.
 fresh := PBEndIndex schema: w2 schema owner: 'acme.catalog.Product' end: 'order_lines'
   element: (w2 schema element: 'acme.catalog.Product' name: 'order_lines').
 c that: 'a later transaction reads the same shared schema' is: w2 schema == s1 equals: true.
 c that: 'a later transaction''s writer answers the keyed ends, key and index names a fresh build answers'
   is: { ends size. ends first == info. info key. info indexes } equals: { 1. true. fresh key. fresh indexes }.
 t2 abort]
  ensure: [space close].
c report displayNl.
