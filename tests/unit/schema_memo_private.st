"EXPECT: ok 7"
"The space's verified memo and the shared schema hand no caller a shared mutable (values phases 1-3, phase 2 review,
 Important 1 and 2; decisions V-23, V-26). The memo keeps one entry { key. model. schema } per verified key, and
 every session over the key reads the schema of that one Array; the schema's retirements map is read by
 checkNotRetired:name:where: for every session over the version. So:
   - the selectors that answer or keep a kept entry are engine selectors (PBSemanticStore _verifiedEntryOf: and
     _entryIn:key:verify:, PBSpaceRegistries _verifiedEntryAt: and _keepVerified:schema:at:), and PBSchema's
     retirements are read through the engine selector _retiredBy (rc6's Schema keeps them private, _retired_by);
   - PBSpaceRegistries >> verifiedEntries answers copies: a caller's at:put: on an entry it answers, or on the key
     of one, reaches no later session, which reads the same shared schema and model as before.
   - a type name the catalog does not describe (a stored record's, an opaque atom's) grows no shared schema: the
     part 'migrations <type>' is kept only for a type of the catalog (phase 2 review, Minor 1).
 The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under ../interop/out; it is left
 in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch tree space db registries s1 model1 entries entry tried later session |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/schema-memo-private.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].
 registries := space registries.
 s1 := (PBEntityReader on: db newTransaction semanticSession) schema.
 model1 := s1 model.
 c that: 'no public selector of PBSemanticStore or PBSpaceRegistries answers or keeps a kept entry'
   is: { PBSemanticStore respondsTo: #verifiedEntryOf:. PBSemanticStore respondsTo: #entryIn:key:verify:.
     registries respondsTo: #verifiedEntryAt:. registries respondsTo: #keepVerified:schema:at:.
     PBSemanticStore respondsTo: #_verifiedEntryOf:. PBSemanticStore respondsTo: #_entryIn:key:verify:.
     registries respondsTo: #_verifiedEntryAt:. registries respondsTo: #_keepVerified:schema:at: }
   equals: #(false false false false true true true true).
 c that: 'no public selector of PBSchema answers its retirements map'
   is: { s1 respondsTo: #retiredBy. s1 respondsTo: #_retiredBy } equals: #(false true).
 entries := registries verifiedEntries.
 entry := entries first.
 c that: 'verifiedEntries answers the kept entry''s contents, in copies'
   is: { entries size. (entry at: 2) == model1. (entry at: 3) == s1.
     entry == (registries verifiedEntries first). (entry at: 1) == (registries verifiedEntries first at: 1) }
   equals: #(1 true true false false).
 "The review's probe, through verifiedEntries: plant in the entry and in its key."
 tried := OrderedCollection new.
 tried add: ([entry at: 3 put: 'planted'. entry at: 2 put: 'planted'. 'changed the copy']
   on: Error do: [:e | e return: e class name]).
 tried add: ([(entry at: 1) at: 1 put: 'planted'. (entry at: 1) at: 4 put: #('planted'). 'changed the copy']
   on: Error do: [:e | e return: e class name]).
 c that: 'a caller may change the copies it was answered'
   is: tried asArray equals: #('changed the copy' 'changed the copy').
 later := PBEntityReader on: db newTransaction semanticSession.
 c that: 'a later session reads the kept schema and model, unchanged by the caller'
   is: { later schema == s1. later schema model == model1. registries verifiedEntries size.
     (registries verifiedEntries first at: 3) == s1 }
   equals: #(true true 1 true).
 c that: 'a later session''s schema answers what a fresh build answers'
   is: { (later schema element: 'acme.sales.Customer' name: 'name') at: 'name'.
     (later schema currentName: 'acme.sales.Customer' name: 'name') }
   equals: #('name' 'name').
 session := db newTransaction semanticSession.
 c that: 'the migrations of a type the catalog does not describe are computed and kept nowhere; a catalog type''s are kept (as a ValueSequence, Task 13c fix round 3)'
   is: { (PBEntityReader on: session) schema == s1.
     session _migrationsOf: 'acme.sales.NoSuchType' model: model1.
     (s1 _part: 'migrations acme.sales.NoSuchType' ifAbsent: [nil]) isNil.
     (session _migrationsOf: 'acme.sales.Customer' model: model1) asArray.
     (s1 _part: 'migrations acme.sales.Customer' ifAbsent: [nil]) notNil }
   equals: #(true #() true #() true)]
  ensure: [space close].
c report displayNl.
