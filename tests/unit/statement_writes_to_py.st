"EXPECT: ok 6"
"A space protoBaseST writes with statement and note writes, read by proto_db v2.0.0rc6 (phase 5, Task 13 fix round 1;
 the global constraint that every write test's space is verified and read back by rc6, as entity_writes.st does).

 protoBaseST writes the database 'ew' (ew_base installed, rc6's module in tests/interop/rc6_entity_modules): a shop,
 an item, five proposals (a definition with qualifiers, evidence and a reason; a scope note; a defined concept; an
 example; a preferred label), then, attributed to another agent with an activity, three acceptances and a
 withdrawal, then a replacement and a retraction, then notes (a text, a list, a map), then a note removed and
 another written. Then:
   1. st_semantic_to_py.sh --written: rc6's verifier accepts the space and its dump equals protoBaseST's
      (_rc6_verify_dumps.sh, compare_dumps.py --exact), rc6's sweeps of every database are answered alike by
      protoBaseST, and rc6 recomposes every version's __semanticCatalog to the stored bytes;
   2. rc6 reads every stored Statement record (py_rc6_statement_stamps.py): its stamps (transaction, sequence,
      attribution, status, supersedes) and every field (kind, subject, value, qualifiers, evidence, reason) are
      what protoBaseST wrote, and the stamps are the versions and positions of the commits that wrote them;
   3. rc6 reads the __semanticNotes root protoBaseST wrote (entity_notes) as protoBaseST reads it."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: 'decimal'.

| c scratch tree space db shop item ann bea p ids read mine plain absent crossed stamps rc6 |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 6 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/statement-writes-to-py.XXXXXX' }) output trimSeparators.
ann := PBAttribution agent: 'ann'.
bea := PBAttribution fields: { 'agent' -> 'bea'. 'activity' -> 'review' }.
"A value as JSON reads it: maps as Dictionaries, sequences as Arrays."
plain := nil.
plain := [:v |
  (v isClassObject not and: [(v isKindOf: PBItemMap) or: [(v isKindOf: PBFrozenDict) or: [v isKindOf: Dictionary]]])
    ifTrue: [| d | d := Dictionary new. (PBItemMap keysOf: v) do: [:k | d at: k put: (plain value: (v at: k))]. d]
    ifFalse: [(v isClassObject not and: [v isString not and: [(v isKindOf: _PBSequence) or: [(v isKindOf: Array) or: [v isKindOf: OrderedCollection]]]])
      ifTrue: [v asArray collect: [:e | plain value: e]]
      ifFalse: [v]]].

"The reader answers no qualifiers and no evidence as an empty map and list; the record stores neither (rc6 reads them
 absent), so both read as nil here."
absent := [:v | (v notNil and: [v isEmpty]) ifTrue: [nil] ifFalse: [v]].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/written').
[db := space newDatabase: 'ew'.
 db run: [:t | t installModule: 'ew_base'].
 item := db run: [:t | | s r |
   s := t semanticSession.
   r := s create: 'ew.Region' with: { 'name' -> 'North' }.
   shop := s create: 'ew.Shop' with: { 'name' -> 'Main'. 'city' -> 'Lyon'. 'region' -> r }.
   (s create: 'ew.Item' with: { 'label' -> 'bolt'. 'qty' -> 5. 'shop' -> shop }) entity] attributedTo: ann.
 p := db run: [:t | | s |
   s := t semanticSession.
   { s propose: 'definition' about: 'ew.Item' value: { 'en' -> 'A part a shop sells' }
       qualifiers: { 'region' -> 'north' } evidence: #('doc:catalogue') reason: 'from the catalogue'.
     s propose: 'scope_note' about: 'ew.Item' value: { 'en' -> 'Only parts in stock' }.
     s propose: 'defined_concept' about: 'ew.Item.big' value: #('>' #('attr' 'qty') #('const' 3)).
     s propose: 'example' about: 'ew.Shop' value: { 'en' -> 'Main street' }.
     s propose: 'pref_label' about: 'ew.Item' value: { 'en' -> 'Part' } }] attributedTo: ann.
 ids := db run: [:t | | s |
   s := t semanticSession.
   { s accept: (p at: 1) reason: 'agreed'. s accept: (p at: 3). s accept: (p at: 5).
     s withdraw: (p at: 4) reason: 'not needed' }] attributedTo: bea.
 db run: [:t | | s |
   s := t semanticSession.
   s replace: (ids at: 3) with: { 'en' -> 'Spare part' } reason: 'clearer'.
   s retract: (ids at: 1) reason: 'obsolete'] attributedTo: ann.
 db run: [:t | | s |
   s := t semanticSession.
   s note: item named: 'colour' value: 'blue'.
   s note: item named: 'sizes' value: #(1 2 3).
   s note: item named: 'meta' value: (PBItemMap new at: 'a' put: 1; at: 'b' put: 'x'; yourself)] attributedTo: ann.
 db run: [:t | | s |
   s := t semanticSession.
   s note: item named: 'colour' value: nil.
   s note: shop named: 'grade' value: 'A'] attributedTo: ann.
 "What protoBaseST reads of its own space: the stamps, the fields and the notes."
 mine := db run: [:t | | s rd items |
   s := t semanticSession.
   rd := PBEntityReader on: s.
   items := (s statementsAbout: nil kind: nil status: nil) asArray.
   { items collect: [:i | { i at: 'id'. i at: 'transaction'. i at: 'sequence'. plain value: (i at: 'attribution' ifAbsent: [nil]).
       i at: 'status'. i at: 'supersedes' ifAbsent: [nil] }].
     items collect: [:i | { i at: 'id'. i at: 'kind'. i at: 'subject'. plain value: (i at: 'value').
       absent value: (plain value: (i at: 'qualifiers' ifAbsent: [nil])). absent value: (plain value: (i at: 'evidence' ifAbsent: [nil])).
       i at: 'reason' ifAbsent: [nil]. i at: 'status'. i at: 'supersedes' ifAbsent: [nil] }].
     Dictionary new
       at: item name put: (plain value: (rd notes: item)); at: shop entity name put: (plain value: (rd notes: shop entity)); yourself }]]
  ensure: [space close].

c that: 'protoBaseST''s stamps: each statement at the version and position of its commit, with its attribution'
  is: (mine first collect: [:x | { x at: 2. x at: 3. x at: 5. (x at: 4) at: 'agent' }])
  equals: #(#(3 0 'proposed' 'ann') #(3 1 'proposed' 'ann') #(3 2 'proposed' 'ann') #(3 3 'proposed' 'ann')
    #(3 4 'proposed' 'ann') #(4 0 'accepted' 'bea') #(4 1 'accepted' 'bea') #(4 2 'accepted' 'bea')
    #(4 3 'superseded' 'bea') #(5 0 'accepted' 'ann') #(5 1 'retracted' 'ann')).

"1. rc6's verifier, the dumps, rc6's sweeps and the recomposition."
crossed := OSProcess run: 'bash' arguments: { '-c'. 'PYTHONPATH="$1" bash ../interop/st_semantic_to_py.sh --written "$2" statement-writes'.
  'crossed'. (FileReference path: '../interop/rc6_entity_modules') fullName. tree , '/written' }.
crossed exitCode = 0 ifFalse: [crossed output displayNl].
c that: 'st_semantic_to_py.sh --written over the space the statement and note writes made: rc6''s verifier, identical dumps, rc6''s sweeps answered alike, every catalog recomposed'
  is: { crossed exitCode. (crossed output lines select: [:l | l beginsWith: 'ok: check']) size } equals: #(0 3).

"2 and 3. rc6 reads the Statement records and the notes root."
stamps := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6:$1" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_statement_stamps.py "$2"'.
  'stamps'. (FileReference path: '../interop/rc6_entity_modules') fullName. tree , '/written' }.
stamps exitCode = 0 ifFalse: [stamps errorOutput displayNl].
rc6 := ((stamps output lines select: [:l | l beginsWith: '{']) collect: [:l | (Import from: 'json') JSON parse: l]) asArray.
read := rc6 detect: [:d | (d at: 'database') = 'ew'] ifNone: [nil].
c that: 'rc6 reads every stored statement''s stamps (transaction, sequence, attribution, status, supersedes) as protoBaseST wrote them'
  is: (EntityCases canonical: (read ifNotNil: [:r | r at: 'statements'])) equals: (EntityCases canonical: mine first).
c that: 'rc6 reads every field of every Statement record (kind, subject, value, qualifiers, evidence, reason) as protoBaseST wrote it'
  is: (EntityCases canonical: (read ifNotNil: [:r | r at: 'items'])) equals: (EntityCases canonical: (mine at: 2)).
c that: 'rc6 reads the __semanticNotes root protoBaseST wrote (entity_notes) as protoBaseST reads it: the item''s list and map, the shop''s text, the removed note gone'
  is: (EntityCases canonical: (read ifNotNil: [:r | r at: 'notes'])) equals: (EntityCases canonical: (mine at: 3)).
c that: 'rc6 reads the attribution of each commit as protoBaseST wrote it'
  is: (read ifNotNil: [:r | ((r at: 'history') collect: [:h | h last ifNotNil: [:a | a at: 'agent']]) asArray])
  equals: #(nil nil 'ann' 'ann' 'bea' 'ann' 'ann' 'ann').
c report displayNl.
