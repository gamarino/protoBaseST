"EXPECT: ok 5"
"The fields of a semantic write (PBSemanticSession class >> _pairs:; phase 5 fix wave, ledger line 108): an Array of
 Associations is taken in its order, as rc6's keyword arguments are; a name given twice is PBValidationError, because
 rc6's keyword arguments cannot repeat a name, so neither value would be the one rc6 writes; and a refused write
 leaves nothing in the transaction. And the order of a statement write's first checks (ledger line 230): a migration
 proposed through a snapshot's session is refused as read-only before its arguments are looked at, as rc6's
 declare_migration calls _writing first (the text taken from rc6: declare_migration('bogus', 'nothing') over
 Snapshot('db', version=0))."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/erp_model'.

| c scratch dir space db tr s refusal before |
c := Check new.
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
dir := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/write-fields-pairs.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: dir).
[db := space newDatabase: 'erp'.
 db run: [:t | t installModule: 'erp_model'].
 tr := db newTransaction.
 s := tr semanticSession.
 before := tr mutableNames size.
 c that: 'a field named twice in an Array of Associations is refused, naming the field'
   is: (refusal value: [s create: 'erp.Person' with: { 'name' -> 'Ann'. 'name' -> 'Bob' }])
   equals: #(#PBValidationError 'A write''s fields name ''name'' more than once').
 c that: 'the refused create wrote nothing'
   is: tr mutableNames size equals: before.
 c that: 'an update naming a field twice is refused alike'
   is: (refusal value: [| ann |
     ann := s create: 'erp.Person' with: { 'name' -> 'Ann' }.
     s update: ann with: { 'name' -> 'Bob'. 'name' -> 'Cid' }])
   equals: #(#PBValidationError 'A write''s fields name ''name'' more than once').
 c that: 'each name once is written, in the order given'
   is: (refusal value: [s create: 'erp.Person' with: { 'name' -> 'Dee' }]) equals: 'no error'.
 tr abort.
 c that: 'a migration through a snapshot''s session is refused as read-only before its arguments are checked'
   is: (refusal value: [(db snapshotAt: db history last) semanticSession
     proposeMigration: 'bogus' about: 'nothing' to: { 'name' -> 'x' } conversion: nil reason: nil])
   equals: #(#PBUserError 'A semantic session over Snapshot(''erp'', version=0) is read-only; write in a transaction (Database.new_transaction)')]
  ensure: [space close].
c report displayNl.
