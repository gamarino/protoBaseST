"EXPECT: ok 6"
"A space protoBaseST writes with a migration, its backfill, a data extension and two promotions, read by proto_db
 v2.0.0rc6 (phase 5, Task 15; the global constraint that every write test's space is verified and read back by rc6,
 as statement_writes_to_py.st does for Task 13).

 protoBaseST writes the database 'ew' (ew_base installed, rc6's module in tests/interop/rc6_entity_modules): three
 tags with a code; a rename of ew.Tag.code to number, accepted; a backfill in batches of two, which completes it; a
 data extension of ew.Tag with an audited rule (a positive number), accepted; the rule promoted to structural and the
 field number promoted to required. Then:
   1. protoBaseST reads its own space: the migration complete, every tag's number under its new name, the rule
      enforced, and a later tag with number 0 refused;
   2. st_semantic_to_py.sh --written: rc6's verifier accepts the space and its dump equals protoBaseST's
      (_rc6_verify_dumps.sh, compare_dumps.py --exact), rc6's sweeps of every database are answered alike by
      protoBaseST, and rc6 recomposes every version's __semanticCatalog to the stored bytes."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree space db ann tags migration extension mine refused crossed rule |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 6 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/migration-writes-to-py.XXXXXX' }) output trimSeparators.
ann := PBAttribution agent: 'ann'.
rule := PBItemMap new.
rule at: 'name' put: 'positive_number'; at: 'scope' put: 'entity'; at: 'enforced' put: false; at: 'level' put: 'audited';
  at: 'meaning' put: 'A tag''s number is positive';
  at: 'expression' put: (PBItemMap new at: 'ast' put: #('>' #('attr' 'number') #('const' 0)); yourself).
space := PBObjectSpace storage: (PBFileStorage path: tree , '/written').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 tags := db run: [:t | | s |
   s := t semanticSession.
   (1 to: 3) collect: [:i | (s create: 'ew.Tag' with: { 'name' -> ('t' , i printString). 'code' -> i }) entity]]
   attributedTo: ann.
 migration := db run: [:t | | s |
   s := t semanticSession.
   s accept: (s proposeMigration: 'rename' about: 'ew.Tag.code' to: { 'name' -> 'number' } conversion: nil reason: 'a clearer name')
     reason: 'agreed'] attributedTo: ann.
 db backfill: migration attributedTo: ann batch: 2.
 extension := db run: [:t | | s |
   s := t semanticSession.
   s accept: (s proposeExtensionOf: 'ew.Tag' elements: { rule } entity: nil) reason: 'agreed'] attributedTo: ann.
 db run: [:t | t semanticSession promote: 'ew.Tag.positive_number' reason: 'every tag is numbered'] attributedTo: ann.
 db run: [:t | t semanticSession promote: 'ew.Tag.number' reason: 'every tag has one'] attributedTo: ann.
 mine := db run: [:t | | s |
   s := t semanticSession.
   { (((s statementsAbout: nil kind: 'migration' status: 'accepted') asArray select: [:i | (i at: 'subject') = 'ew.Tag.code'])
       collect: [:i | (i at: 'value') at: 'state']).
     tags collect: [:e | | reader | reader := PBEntityReader on: s. reader attribute: 'number' of: (reader versionAt: e name)] }].
 refused := [db run: [:t | t semanticSession create: 'ew.Tag' with: { 'name' -> 't0'. 'number' -> 0 }] attributedTo: ann.
     'written'] on: PBConstraintError do: [:e | e return: 'refused']]
  ensure: [space close].

c that: 'the backfill completes the rename: the rename''s chain is declared, backfilling (the first batch), complete (the last)'
  is: mine first asArray equals: #('declared' 'backfilling' 'complete').
c that: 'every tag reads its number under the new name'
  is: (mine at: 2) asArray equals: #(1 2 3).
c that: 'the extension''s rule, promoted, refuses a tag with number 0'
  is: refused equals: 'refused'.
c that: 'the migration and the extension were written as statements'
  is: { migration isString. extension isString } equals: #(true true).

crossed := OSProcess run: 'bash' arguments: { '-c'. 'PYTHONPATH="$1" bash ../interop/st_semantic_to_py.sh --written "$2" migration-writes'.
  'crossed'. (FileReference path: '../interop/rc6_entity_modules') fullName. tree , '/written' }.
crossed exitCode = 0 ifFalse: [crossed output displayNl].
c that: 'st_semantic_to_py.sh --written over the space the migration, backfill, extension and promotions made: rc6''s verifier, identical dumps, rc6''s sweeps answered alike, every catalog recomposed'
  is: { crossed exitCode. (crossed output lines select: [:l | l beginsWith: 'ok: check']) size } equals: #(0 3).
c that: 'the harness ran with the rc6 venv'
  is: (crossed output includesSubstring: 'FAIL') equals: false.
c report displayNl.
