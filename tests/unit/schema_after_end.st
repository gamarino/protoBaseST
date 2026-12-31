"EXPECT: ok 3"
"A version read before its transaction ended answers respondsTo: and resolve: after it (values phases 1-3, Task 8
 fix round 1; characterization of e91f771, before Task 8). Both read the version's schema outside the session's
 read claim (PBEntityVersion >> _answers:, _registryView), so the schema must not check the transaction again once
 the session holds its verified model. Before Task 8 the session kept its schema; since Task 8 a session over the
 stored catalog reads the schema its verified key shares, and builds it itself (from the model it holds) when no
 session over the key has built one yet; one with statements of its own, or over a version without a key, builds
 it from the model it holds at every call (PBSemanticSession >> _schema). Three sessions over one transaction each,
 the transaction aborted after the version was read:
   - over the stored catalog (it reads the schema its key shares, built by the first session over the key that
     needed it);
   - with a statement of its own (a proposed scope note: no pending catalog);
   - over a version without a key. A stored version always has one, so the session is made in the state
     PBSemanticStore _verifiedEntryOf: answers for a version without one: { nil. model. nil } (before Task 8 the
     session held the model itself).
 Each answers true to respondsTo: #name and the stored name to resolve: 'name' (its value), as e91f771 answers."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch dir space db cell after tr s model |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
dir := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/schema-after-end.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
"The answers of a version of the session aSession's transaction, read before the transaction is aborted."
after := [:aSession | | v answer |
  v := (PBEntityReader on: aSession) versionAt: cell name.
  aSession transaction abort.
  answer := [{ v respondsTo: #name. (v resolve: 'name') value }] on: Error do: [:e | e return: { e class name. e messageText }].
  answer].
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].
 db run: [:t | | company |
   company := (t semanticSession create: 'acme.core.Company' with: { 'name' -> 'ACME' }) entity.
   cell := (t semanticSession create: 'acme.sales.Customer' with: { 'name' -> 'Customer 1'.
     'credit_limit' -> (Decimal fromString: '1'). 'company' -> company }) entity].
 c that: 'a session over the stored catalog: its version answers after the abort'
   is: (after value: db newTransaction semanticSession) equals: #(true 'Customer 1').
 tr := db newTransaction.
 s := tr semanticSession.
 s propose: 'scope_note' about: 'acme.sales.Customer' value: { 'en' -> 'People who buy' }.
 c that: 'a session with a statement of its own: its version answers after the abort'
   is: { s _pendingCatalog. after value: s } equals: #(false #(true 'Customer 1')).
 tr := db newTransaction.
 model := tr semanticSession _verified.
 s := PBSemanticSession basicNew _setSnapshot: (_PBTransactionVersion on: tr) validAt: nil
   verified: (((PBSemanticStore respondsTo: #_verifiedEntryOf:) or: [PBSemanticStore respondsTo: #verifiedEntryOf:])
     ifTrue: [{ nil. model. nil }] ifFalse: [model]).
 c that: 'a session over a version without a key: its version answers after the abort'
   is: (after value: s) equals: #(true 'Customer 1')]
  ensure: [space close].
c report displayNl.
