"EXPECT: ok 18"
"An entity version answers the names its registry defines for its record (plan phase 3, Task 20 fix round 1;
 decision P3-46), compared with what proto_db v2.0.0rc6 answers.

 ../interop/py_rc6_registry_names.py builds examples/model/build_modules.py's database with the rc6 venv into a
 mktemp -d directory (left in place: the unattended run deletes nothing) and records what rc6's semantic version of
 deal 1 answers, at the newest version and at the one before erp_crm was installed: label (erp_crm's method, which
 calls erp_labels' through _super(): here this inherited label, through the view context P3-46 adds), currency (a
 data default), the module of the label found, label called with an argument (Python's TypeError), base's keyword
 method read_data_file called from outside a method (its refusal), and a misspelt name. Here the same deal, read
 through aSnapshot model, is asked the same:
 - a unary message a module defines answers as rc6's (label, currency), and resolve: names rc6's module;
 - a keyword message whose definition is a method runs it (read_data_file:, refused as rc6 refuses it, with the
   text docs/deviations.md maps), and respondsTo: answers true for it;
 - a message whose arity the definition does not take (label:, read_data_file, currency:) is doesNotUnderstand:,
   and respondsTo: answers false (rc6 raises TypeError calling label(3));
 - a name nothing defines stays doesNotUnderstand: (S3-A; rc6 reads None, a recorded departure);
 - the plain view of the same stored record (aSnapshot view:) answers as rc6 does since phase 5, Task 14 (G4,
   decision P5-16): the record takes its type's implicit parent, so label (whose method's inherited lookup takes the
   same parent), currency and resolve: answer as the version does; before Task 14 it answered nil, nil and a miss,
   a documented deviation, now retired.

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.

| c json tree made rc6 answer refusal db now before deal dealBefore plain snap |
c := Check new.
json := (Import from: 'json') JSON.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && export PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 && "$PY_RC6" -I ../interop/py_rc6_registry_names.py "$1/space" "$1/rc6.jsonl"'.
  'record'. tree }.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
c that: 'rc6 built the database and recorded its answers' is: { made exitCode. made output trimSeparators }
  equals: #(0 'recorded 9 reads').
rc6 := Dictionary new.
((FileReference path: tree , '/rc6.jsonl') contents subStrings: (String with: Character lf)) do: [:line |
  | entry | entry := json parse: line. rc6 at: (entry at: 'key') put: (entry at: 'outcome')].
answer := [:aKey | (rc6 at: aKey) at: 'answer'].
refusal := [:aKey | (rc6 at: aKey) at: 'refusal'].

db := (PBObjectSpace storage: (PBFileStorage path: tree , '/space')) openDatabase: 'erp'.
snap := db snapshotAt: db history first.
now := snap model.
deal := ((now extentOf: 'erp.Opportunity') where: ((PBAttr named: 'number') eq: 1)) members first.
before := (db snapshotAt: (db history at: 2)) model.
dealBefore := before entityAt: deal cell.

"Unary messages a module defines: a method (its inherited call through the view context) and a data default."
c that: 'label: erp_crm''s method around erp_labels'', as rc6 answers' is: deal label equals: (answer value: 'now.label').
c that: 'currency: erp_crm''s data default, as rc6 answers' is: deal currency equals: (answer value: 'now.currency').
c that: 'resolve: names the module rc6''s label comes from' is: (deal resolve: 'label') module
  equals: (answer value: 'now.label_module').
c that: 'before erp_crm: erp_labels'' label alone, as rc6 answers' is: dealBefore label equals: (answer value: 'before.label').
c that: 'before erp_crm: erp_labels'' currency, as rc6 answers' is: dealBefore currency
  equals: (answer value: 'before.currency').
c that: 'before erp_crm: resolve: names erp_labels, as rc6' is: (dealBefore resolve: 'label') module
  equals: (answer value: 'before.label_module').
c that: 'respondsTo: answers true for the module''s method and data default'
  is: { deal respondsTo: #label. deal respondsTo: #currency } equals: #(true true).

"A keyword message whose definition is a method runs it: base's read_data_file, refused outside a method as rc6
 refuses it (rc6's class ProtoUserError; the text's tail, which docs/deviations.md maps, is rc6's)."
c that: 'rc6 refuses read_data_file from outside a method (ProtoUserError, the text''s tail below)'
  is: { (refusal value: 'now.read_data_file') at: 'class'.
    ((refusal value: 'now.read_data_file') at: 'text') includesSubstring: 'to name the registry module whose data file it reads' }
  equals: #('ProtoUserError' true).
c that: 'read_data_file: runs base''s method, refused with rc6''s text''s tail'
  signals: PBUserError containing: 'to name the registry module whose data file it reads'
  during: [deal read_data_file: 'none.txt'].
c that: 'respondsTo: answers true for the keyword method' is: (deal respondsTo: #read_data_file:) equals: true.

"A message whose arity the definition does not take is doesNotUnderstand:, and respondsTo: answers false (rc6:
 label(3) raises TypeError)."
c that: 'rc6 refuses label called with an argument (TypeError)'
  is: ((refusal value: 'now.label_called_with_an_argument') at: 'class') equals: 'TypeError'.
c that: 'label: is doesNotUnderstand:' signals: MessageNotUnderstood containing: 'label:' during: [deal label: 3].
c that: 'read_data_file without its argument is doesNotUnderstand:'
  signals: MessageNotUnderstood containing: 'read_data_file' during: [deal read_data_file].
c that: 'currency: (a data default sent a keyword) is doesNotUnderstand:'
  signals: MessageNotUnderstood containing: 'currency:' during: [deal currency: 'X'].
c that: 'respondsTo: answers false where the arity does not match'
  is: { deal respondsTo: #label:. deal respondsTo: #read_data_file. deal respondsTo: #currency: } equals: #(false false false).

"A name nothing defines: rc6 reads None; here it stays doesNotUnderstand: (S3-A, P3-27)."
c that: 'a misspelt name: rc6 None, here doesNotUnderstand: and respondsTo: false'
  is: { answer value: 'now.misspelt'. [deal labl. 'answered'] on: MessageNotUnderstood do: [:e | e return: 'dnu'].
    deal respondsTo: #labl }
  equals: { nil. 'dnu'. false }.

"The plain view of the stored record takes its type's implicit parent since phase 5, Task 14 (G4, P5-16)."
plain := snap view: (snap getMutable: deal cell).
c that: 'a plain view takes its type''s implicit parent (G4): label, currency and resolve: answer as rc6''s'
  is: { plain label. plain currency. (plain resolve: 'label') module }
  equals: { answer value: 'now.label'. answer value: 'now.currency'. answer value: 'now.label_module' }.
c report displayNl.
