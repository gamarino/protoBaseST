"EXPECT: ok 7"
"A space protoBaseST writes over the ER/UML additions, read by proto_db v2.0.0rc6 (phase 5, Task 16; D84; the global
 constraint that every write test's space is verified and read back by rc6, as migration_writes_to_py.st does for
 Task 15).

 protoBaseST writes the database 'uml' (acme_uml installed): a car (a subtype of the disjoint Vehicle), a circle (a
 subtype of the complete Shape), a team of three players (an end bound 2..5) and a ticket with a value of the
 enforced enumeration acme.uml.Priority; and the database 'lc' (acme_lc): a door whose state follows its lifecycle
 open -> closed -> locked. Then:
   1. protoBaseST reads its own space back, and refuses what the features forbid: a shape of the complete type
      itself, a ticket whose priority is not a value of the enumeration, a door's state from locked to open;
   2. st_semantic_to_py.sh --written: rc6's verifier accepts the space and its dump equals protoBaseST's
      (_rc6_verify_dumps.sh, compare_dumps.py --exact), rc6's sweeps of every database are answered alike by
      protoBaseST, and rc6 recomposes every version's __semanticCatalog to the stored bytes."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c scratch tree space uml lc ann car team door mine refusal refused crossed |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 7 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/uml-writes-to-py.XXXXXX' }) output trimSeparators.
ann := PBAttribution agent: 'ann'.
"The class and text of what aBlock signals, or 'written'."
refusal := [:aBlock | [aBlock value. 'written'] on: Error do: [:e | e return: { e class name. e messageText }]].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/written').
[uml := space newDatabase: 'uml'.
 uml run: [:t | t installModule: 'acme_uml'].
 car := uml run: [:t | (t semanticSession create: 'acme.uml.Car' with: { 'name' -> 'c1'. 'seats' -> 4 }) entity]
   attributedTo: ann.
 uml run: [:t | t semanticSession create: 'acme.uml.Circle' with: { 'label' -> 'o' }] attributedTo: ann.
 team := uml run: [:t | | s team |
   s := t semanticSession.
   team := (s create: 'acme.uml.Team' with: { 'name' -> 'blue' }) entity.
   (1 to: 3) do: [:i | | player |
     player := (s create: 'acme.uml.Player' with: { 'name' -> ('p' , i printString) }) entity.
     s link: team role: 'members' to: player].
   team] attributedTo: ann.
 uml run: [:t | t semanticSession create: 'acme.uml.Ticket' with: { 'priority' -> 'high'. 'tag' -> 'red' }]
   attributedTo: ann.
 lc := space newDatabase: 'lc'.
 lc run: [:t | t installModule: 'acme_lc'].
 door := lc run: [:t | (t semanticSession create: 'acme.lc.Door' with: { 'state' -> 'open' }) entity] attributedTo: ann.
 lc run: [:t | t semanticSession update: door with: { 'state' -> 'closed' }] attributedTo: ann.
 lc run: [:t | t semanticSession update: door with: { 'state' -> 'locked' }] attributedTo: ann.
 refused := {
   refusal value: [uml run: [:t | t semanticSession create: 'acme.uml.Shape' with: { 'label' -> 'x' }] attributedTo: ann].
   refusal value: [uml run: [:t | t semanticSession create: 'acme.uml.Ticket' with: { 'priority' -> 'urgent' }]
     attributedTo: ann].
   refusal value: [lc run: [:t | t semanticSession update: door with: { 'state' -> 'open' }] attributedTo: ann] }.
 mine := {
   uml run: [:t | | reader | reader := PBEntityReader on: t semanticSession.
     reader attribute: 'seats' of: (reader versionAt: car name)].
   uml run: [:t | | reader | reader := PBEntityReader on: t semanticSession.
     (reader attribute: 'members' of: (reader versionAt: team name)) size].
   lc run: [:t | | reader | reader := PBEntityReader on: t semanticSession.
     reader attribute: 'state' of: (reader versionAt: door name)] }]
  ensure: [space close].

c that: 'protoBaseST reads its writes back: the car''s seats, the team''s three members, the door locked'
  is: mine equals: #(4 3 'locked').
c that: 'a shape of the complete type itself is refused (rc6 _check_instantiable)'
  is: refused first
  equals: { 'PBValidationError'. 'create(''acme.uml.Shape''): ''acme.uml.Shape'' is complete: every entity is of one of its subtypes; an entity is of one of its subtypes [''acme.uml.Circle'', ''acme.uml.Square'']' }.
"The two texts are rc6's, taken from its run of the same writes (fix wave, ledger line 256; the door's cell name in
 place of rc6's label)."
c that: 'a ticket whose priority is not a value of acme.uml.Priority is refused (rc6 _check_enumeration)'
  is: (refused at: 2)
  equals: #('PBConstraintError' 'create(''acme.uml.Ticket''): ''urgent'' is not a value of the enforced enumeration ''acme.uml.Priority'' of acme.uml.Ticket.priority: [''low'', ''high'']').
c that: 'a door''s state from locked to open is refused (rc6 _check_transition)'
  is: (refused at: 3)
  equals: { 'PBConstraintError'. 'update(''' , door name , '''): locked -> open is not a transition of the lifecycle of acme.lc.Door.state (from locked: closed)' }.

"rc6's code of the two modules, from the tag (../ProtoBase, read only), under the import paths the space lists."
crossed := OSProcess run: 'bash' arguments: { '-c'. 'set -e; repo="${PROTOBASE_REPO:-../../../ProtoBase}";
  tag="$(sed -n ''s/^TAG_COMMIT="\(.*\)"$/\1/p'' ../interop/setup_venv_rc6.sh)"; mkdir -p "$2";
  git -C "$repo" show "$tag:tests/unit/semantic_modules/acme_uml.py" > "$2/acme_uml.py";
  git -C "$repo" show "$tag:tests/unit/semantic_modules/acme_lifecycle.py" > "$2/acme_lc.py";
  PYTHONPATH="$2" bash ../interop/st_semantic_to_py.sh --written "$1" uml-writes'.
  'crossed'. tree , '/written'. tree , '/modules' }.
crossed exitCode = 0 ifFalse: [crossed output displayNl. crossed errorOutput displayNl].
c that: 'st_semantic_to_py.sh --written over the space the ER/UML writes made: rc6''s verifier, identical dumps, rc6''s sweeps answered alike, every catalog recomposed'
  is: { crossed exitCode. (crossed output lines select: [:l | l beginsWith: 'ok: check']) size } equals: #(0 3).
c that: 'the harness ran with the rc6 venv'
  is: (crossed output includesSubstring: 'FAIL') equals: false.
c that: 'the space is closed after the writes (nothing of the test runs under the space root)'
  is: space isClosed equals: true.
c report displayNl.
