"EXPECT: ok 3"
"test_rc4_database_without_semantic_catalog (proto_db v2.0.0rc6 tests/unit/test_semantic_catalog_store.py; plan phase
 5, Task 8): a database written by code that declares acme_sales without the semantic layer (the rc4 shape: rc6's
 rc4_acme_sales.py, an extension of acme.sales.Order with a data default and a method, no descriptor) has no
 semantic catalog; the first install that adds a module writes one holding every listed module's contributions
 (rc6 install_module: a database without a catalog gets one at its first install that adds a module), and the
 database's data reads as before.

 rc6 runs the writer in a process of its own, since a process declares a registry module name once; here the
 writer's space and the reader's are opened over module directories of their own (PBModuleDirectory modules:), so
 the image holds both classes named acme_sales and never looks the name up in the image directory. The two refusal
 texts of rc6's first half (semantic(tr).catalog() and Order.describe over the rc4-shaped database) are replayed
 where phase 3 ported them (semantic_loading.st). The work directory is a new mktemp -d under $WORK/scratch when
 WORK is set, else under ../interop/out; it is left for the caller."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_delivery'.

"rc4_acme_sales.py: the module acme_sales without the semantic layer."
PBModule subclass: #Rc4AcmeSalesModule.
Rc4AcmeSalesModule class >> moduleName ^ 'acme_sales'.
Rc4AcmeSalesModule class >> depends ^ #().
Rc4AcmeSalesModule class >> extensions ^ { Rc4AcmeSalesOrder }.
PBExtension subclass: #Rc4AcmeSalesOrder.
Rc4AcmeSalesOrder class >> extends ^ 'acme.sales.Order'.
Rc4AcmeSalesOrder class >> state ^ 'open'.
Rc4AcmeSalesOrder >> describe_number ^ 'order ' , self number printString.

| c scratch dir space db stored writer reader names |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
dir := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-install-rc4.XXXXXX' }) output trimSeparators.
writer := PBModuleDirectory modules: { PBBaseModule. Rc4AcmeSalesModule }.
reader := PBModuleDirectory modules: { PBBaseModule. AcmeSalesModule. AcmeDeliveryModule }.

space := PBObjectSpace storage: (PBFileStorage path: dir) directory: writer.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'acme_sales'].
db run: [:t | t setRootObject: 'order'
  value: (PBObject withAll: { 'number' -> 7 } parents: { t catalogObject: 'acme.sales.Order' })].
space close.

space := PBObjectSpace storage: (PBFileStorage path: dir) directory: reader.
db := space openDatabase: 'db'.
c that: 'test_rc4_database_without_semantic_catalog: no catalog, the order reads through the registry'
  is: (db newTransactionDo: [:t | | order | order := t view: (t getRootObject: 'order').
    { t getRootObject: '__semanticCatalog'. order number. order state }])
  equals: #(nil 7 'open').
db run: [:t | t installModule: 'acme_delivery'].
stored := db newTransactionDo: [:t | PBCatalogModel fromAtoms: t].
names := #('base' 'acme_sales' 'acme_delivery').
c that: 'test_rc4_database_without_semantic_catalog: the first install writes the catalog of the whole list'
  is: { (stored at: 'module_set') asArray.
    (PBCatalogModel canonicalBytes: stored) = (PBCatalogModel canonicalBytes: (PBSemanticStore mergedModel: nil
      registry: (PBRegistry _build: (PBRegistry _checkList: names) declarations: (PBRegistry declarationsOf: names in: reader))
      statements: nil)) }
  equals: { #('acme_delivery' 'acme_sales' 'base'). true }.
c that: 'test_rc4_database_without_semantic_catalog: describe shows the new field, the order still reads'
  is: (db newTransactionDo: [:t | { (((t semanticSession describe: 'acme.sales.Order') at: 'attributes') collect: [:a | a at: 'name']) asArray includes: 'delivery_date'.
    (t view: (t getRootObject: 'order')) number }])
  equals: #(true 7).
space close.
c report displayNl.
