"EXPECT: ok 4"
"The pending model is composed from the states it is kept for (phase 5 fix wave, final review F11). PBSemanticStore
 _pendingVerifiedModelOf: keys the verified model a transaction's commit would write on the two immutable pending
 states it read (the installs and the statements), and used to compose it from a second read of the transaction's
 current states. The P5-32 claim keeps other threads out, so the two reads agreed only by construction: no write of
 this thread runs between them. The composition now takes the states it is keyed on
 (_composePendingModelOf:transaction:installs:statements:), and the modules listed and the registry they resolve
 through come from those installs (PBTransaction >> _installedNamesIn:, _registryFor:).

 Checked in one transaction over a database whose committed version installs acme_sales: the states read before an
 install of acme_delivery compose no pending model, although the transaction's current states hold that install
 (a second read would have composed it); the current states compose a model that holds acme_delivery; the model
 the transaction's catalog reads is that model's module set; and the modules listed for the earlier state are the
 committed ones, where the current state adds acme_delivery."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

| c scratch tree space db answer |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/pending-model-keyed.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'pm'.
 db run: [:t | t installModule: 'acme_sales'].
 answer := db run: [:t | | installs0 statements0 view m0 m1 read |
   installs0 := t _installState.
   statements0 := t _statementState.
   t installModule: 'acme_delivery'.
   view := _PBTransactionVersion on: t.
   m0 := PBSemanticStore _composePendingModelOf: view transaction: t installs: installs0 statements: statements0.
   m1 := PBSemanticStore _composePendingModelOf: view transaction: t installs: t _installState statements: t _statementState.
   read := PBSemanticStore verifiedModelOf: view.
   { m0. (m1 at: 'module_set') asArray asSortedCollection asArray. (read at: 'module_set') asArray asSortedCollection asArray.
     { (t _installedNamesIn: installs0) asArray. (t _installedNamesIn: t _installState) asArray } }]]
  ensure: [space close].
c that: 'the states read before the install compose no pending model (nothing pending in them)'
  is: answer first equals: nil.
c that: 'the current states compose a model that holds acme_delivery beside the committed modules (base, which acme_sales needs, among them)'
  is: (answer at: 2) equals: #('acme_delivery' 'acme_sales' 'base').
c that: 'the transaction''s catalog reads the model of its current pending state'
  is: (answer at: 3) equals: (answer at: 2).
c that: 'the modules listed follow the install state given: the committed one alone, then with the pending install'
  is: (answer at: 4) equals: #(#('base' 'acme_sales') #('base' 'acme_sales' 'acme_delivery')).
c report displayNl.
