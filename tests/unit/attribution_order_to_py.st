"EXPECT: ok 6"
"The attribution keeps the caller's order, as rc6 keeps it (phase 5 fix wave, final review F8). rc6's
 _checked_attribution (transactions.py:598) answers dict(attribution), the caller's insertion order, and the commit
 stamps that dict into every statement it writes (:4167, the map 'attribution'), so the order is in the bytes. The
 DatabaseRoot's Attribution record is not concerned: a catalog record keeps its fields in the type's order on both
 sides (atoms.py _CatalogRecord).

 protoBaseST's side: PBTransaction class >> checkedAttribution: answers the fields in the order of an Array of
 Associations, a PBItemMap or a PBFrozenDict; a Dictionary, which has no order, and a PBAttribution (which rc6 does
 not take) in PBAttribution attributionFields order, rc6's as_dict order.

 The crossed half: protoBaseST writes the database 'ao' (ew_base installed, rc6's module in
 tests/interop/rc6_entity_modules) and three statements, each in a transaction of its own, attributed by an Array
 in a non-canonical order (source, agent, activity), a PBItemMap in another (activity, on_behalf_of, agent) and a
 Dictionary. rc6 then reads each stored Statement record's bytes and compares them with the record it would write
 itself for the same caller's attribution (../interop/py_rc6_attribution_order.py: the stored payload with its
 attribution replaced by encode_value(_checked_attribution(caller)), packed as FileStorage.push_atom packs): the
 bytes are the same, and the stored order is the caller's. The comparison's own control: the stored payload packed
 again unchanged gives its own bytes. Without the rc6 interop venv the file ends with a SKIP line after the
 protoBaseST checks."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.

| c json scratch tree space db item shop region expect run lines |
c := Check new.
json := (Import from: 'json') JSON.

"=== protoBaseST's side ==="
c that: 'an Array of Associations keeps its order'
  is: (PBTransaction checkedAttribution: { 'source' -> 'crm:7'. 'agent' -> 'bot'. 'activity' -> 'load' }) keys asArray
  equals: #('source' 'agent' 'activity').
c that: 'a PBItemMap and a PBFrozenDict keep theirs'
  is: { (PBTransaction checkedAttribution: (PBItemMap new at: 'activity' put: 'audit'; at: 'on_behalf_of' put: 'ann';
          at: 'agent' put: 'svc'; yourself)) keys asArray.
        (PBTransaction checkedAttribution: (PBFrozenDict withAssociations: { 'on_behalf_of' -> 'ann'. 'agent' -> 'svc' })) keys asArray }
  equals: #(#('activity' 'on_behalf_of' 'agent') #('on_behalf_of' 'agent')).
c that: 'a Dictionary and a PBAttribution answer the fields in attributionFields order'
  is: { (PBTransaction checkedAttribution: (Dictionary new at: 'source' put: 's'; at: 'agent' put: 'a'; at: 'activity' put: 'x'; yourself)) keys asArray.
        (PBTransaction checkedAttribution: (PBAttribution fields: { 'source' -> 's'. 'agent' -> 'a' })) keys asArray }
  equals: #(#('agent' 'activity' 'source') #('agent' 'source')).

"=== the space protoBaseST writes ==="
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/attribution-order.XXXXXX' }) output trimSeparators.
item := { 'source' -> 'crm:7'. 'agent' -> 'bot'. 'activity' -> 'load' }.
shop := PBItemMap new at: 'activity' put: 'audit'; at: 'on_behalf_of' put: 'ann'; at: 'agent' put: 'svc'; yourself.
region := Dictionary new at: 'source' put: 'erp'; at: 'agent' put: 'cli'; yourself.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/written').
[db := space newDatabase: 'ao'.
 db run: [:t | t installModule: 'ew_base'].
 db run: [:t | t semanticSession propose: 'scope_note' about: 'ew.Item' value: { 'en' -> 'Parts' }] attributedTo: item.
 db run: [:t | t semanticSession propose: 'scope_note' about: 'ew.Shop' value: { 'en' -> 'Shops' }] attributedTo: shop.
 db run: [:t | t semanticSession propose: 'scope_note' about: 'ew.Region' value: { 'en' -> 'Regions' }] attributedTo: region.
 c that: 'protoBaseST reads each statement''s attribution back in the order it stamped'
   is: ((db run: [:t | ((t semanticSession statementsAbout: nil kind: nil status: nil) asArray
       collect: [:i | (i at: 'subject') -> (PBItemMap keysOf: (i at: 'attribution')) asArray]) asArray])
       asSortedCollection: [:x :y | x key <= y key]) asArray
   equals: { 'ew.Item' -> #('source' 'agent' 'activity'). 'ew.Region' -> #('agent' 'source').
     'ew.Shop' -> #('activity' 'on_behalf_of' 'agent') }]
  ensure: [space close].

"=== rc6's side ==="
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 2 checks not run' displayNl.
  Smalltalk exit: 0].
"The callers' attributions as JSON pairs, in their order (the Dictionary's as rc6 reads a mapping without an
 order of its own: the canonical one protoBaseST answers for it)."
expect := json stringify: {
  { 'ew.Item'. item collect: [:a | { a key. a value }] }.
  { 'ew.Shop'. (PBItemMap keysOf: shop) asArray collect: [:k | { k. shop at: k }] }.
  { 'ew.Region'. #('agent' 'source') collect: [:k | { k. region at: k }] } }.
run := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6:$1" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_attribution_order.py "$2" ao "$3"'.
  'order'. (FileReference path: '../interop/rc6_entity_modules') fullName. tree , '/written'. expect }.
run exitCode = 0 ifFalse: [run errorOutput displayNl].
lines := (run output lines select: [:l | l beginsWith: 'ew.']) asSortedCollection asArray.
c that: 'rc6 finds the three statements, and repacking a stored payload unchanged gives its own bytes (the control)'
  is: { run exitCode. lines collect: [:l | l endsWith: 'repack=true'] }
  equals: #(0 #(true true true)).
c that: 'each stored Statement record is byte for byte the record rc6 writes for that caller''s attribution, in the caller''s order'
  is: (lines collect: [:l | l copyReplaceAll: ' repack=true' with: ''])
  equals: #('ew.Item stored=source,agent,activity same_bytes=true' 'ew.Region stored=agent,source same_bytes=true'
    'ew.Shop stored=activity,on_behalf_of,agent same_bytes=true').
c report displayNl.
