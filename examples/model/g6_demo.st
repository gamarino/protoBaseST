"g6_demo.st: the Smalltalk half of the G6 demonstration (phase 5, Task 20; the talk script is examples/model/G6.md).

 Usage: protost g6_demo.st <space> <directory>
 Run it through examples/model/g6_demo.sh, which builds the space first with proto_db v2.0.0rc6
 (examples/model/build_erp.py) and then lets proto_db read back what this program wrote
 (examples/model/g6_python_reads_back.py). STPATH must hold the repository's src directory.

 What it does, over the database 'erp' of <space>, a database written by proto_db in Python:
   1. it describes two types of the model, erp.Person and erp.Opportunity, and answers two questions about Ann's
      pipeline, at the newest version proto_db wrote;
   2. in one transaction, attributed to Ann, it proposes the new entity type erp.SupportTicket (a number, a
      subject, the contact who raised it) and a data extension of the code type erp.Person (a phone number). A
      proposal is data: no class is written, nothing changes in the model yet;
   3. in a second transaction, attributed to the model's reviewer, it accepts both proposals, creates three
      support tickets and gives Lena Ruiz a phone number;
   4. at the new version, it describes erp.SupportTicket and the extended erp.Person, lists the tickets with the
      type of each (aSession typeOf: aVersion), counts Lena's tickets and lists the contacts with a phone;
   5. it evolves the model: in a third transaction, attributed to the model's reviewer, it proposes and accepts a
      migration, the rename of erp.SupportTicket.subject to title (decision P5-47). The stored tickets are not
      rewritten: a read at the new version converts them, and a read at the version before still sees subject. At
      the new version it describes erp.SupportTicket and lists the tickets by their title.
 Between steps 2 and 3 it also describes erp.Person at the version of the proposals, which have changed nothing.
 Each question is recorded with the version it read: <directory>/requests.jsonl holds one request per line
 ({label, database, ref, call, args}: call 'describe', 'query' or 'type_of', args in the typed JSON forms that
 proto_db's agent interface reads back with from_json), and <directory>/st.jsonl protoBaseST's outcome of each,
 in the same order ({answer, members}, the forms of tests/interop/py_rc6_semantic_record.py, written through
 PBSemanticJson). g6_python_reads_back.py answers the same requests with proto_db, and g6_demo.sh compares the
 two files strictly (tests/interop/compare_semantic.py --strict).
 The program checks what it prints; its last line is 'g6 demo ok (N checks)', or 'g6 demo FAILED (...)' with exit
 status 1."
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.

| args json dir dumps row requests outcomes checks failed check ask names space db ann reviewer before after
  refBefore refAfter person opportunity pipeline total ids ticket extended tickets types lenaCount phones
  ticketTree proposed refProposed pending evolved refEvolved renamed retitled |
args := Smalltalk arguments.
args size = 2 ifFalse: ['usage: protost g6_demo.st <space> <directory>' displayNl. Smalltalk exit: 2].
dir := args at: 2.
json := (Import from: 'json') JSON.

"JSON text of JSON-ready data (PBSemanticJson toJson: forms)."
dumps := [:data | | stream | stream := WriteStream on: String new. PBSemanticJson writeJson: data on: stream.
  stream contents].
requests := WriteStream on: String new.
outcomes := WriteStream on: String new.
checks := 0.
failed := 0.
check := [:what :actual :expected |
  checks := checks + 1.
  actual = expected
    ifTrue: [('     check: ' , what , ': ok') displayNl]
    ifFalse: [
      failed := failed + 1.
      ('     check: ' , what , ': FAIL, expected ' , expected printString , ', got ' , actual printString) displayNl]].

"Ask aSession, which reads the version aRef names, the question aCall with anArgsText (JSON, typed forms), and
 record both: the request, and protoBaseST's outcome in the recorder's form (a query's members moved out of its
 answer). 'type_of' is the type of each member of the query args' tree, asked of the session (F18). Answers the
 answer."
ask := [:label :session :ref :call :argsText | | callArgs answer members request outcome |
  callArgs := json parse: argsText.
  call = 'describe' ifTrue: [answer := session describe: (callArgs at: 'type_name')].
  call = 'query' ifTrue: [
    answer := session query: (PBSemanticJson fromJson: (callArgs at: 'tree') kind: 'record')
      members: (callArgs at: 'members') == true].
  call = 'type_of' ifTrue: [
    answer := ((session query: (PBSemanticJson fromJson: (callArgs at: 'tree') kind: 'record') members: true)
      at: 'members') asArray collect: [:version | (session typeOf: version) name]].
  answer isNil ifTrue: [PBUnexpectedError signal: 'g6_demo.st: no such call ' , call printString].
  members := nil.
  (call = 'query' and: [answer includesKey: 'members']) ifTrue: [
    members := PBSemanticJson toJson: (answer at: 'members').
    answer := answer copy.
    answer removeKey: 'members'].
  request := Dictionary new.
  request at: 'label' put: label; at: 'database' put: 'erp'; at: 'ref' put: ref; at: 'call' put: call;
    at: 'args' put: callArgs.
  outcome := Dictionary new.
  outcome at: 'answer' put: (PBSemanticJson toJson: answer); at: 'members' put: members.
  requests nextPutAll: (dumps value: request); nextPutAll: (String with: Character lf).
  outcomes nextPutAll: (dumps value: outcome); nextPutAll: (String with: Character lf).
  answer].
names := [:described | ((described at: 'attributes') asArray collect: [:a | a at: 'name']) asArray].
"A row of a query's answer as the talk shows it: the values of aKeys, in that order, in their JSON forms."
row := [:aRow :aKeys | '     ' , ('   ' join: (aKeys collect: [:k | | v |
  v := PBSemanticJson toJson: (aRow at: k).
  v isString ifTrue: [v] ifFalse: [v printString]]))].

ann := PBAttribution fields: { 'agent' -> 'ann'. 'activity' -> 'support desk design' }.
reviewer := PBAttribution fields: { 'agent' -> 'model-review'. 'activity' -> 'model review' }.
ticketTree := '{"from": ["extent", "erp.SupportTicket"], "order_by": [[["attr", "number"], "asc"]], "select": ["number", "subject"]}'.
space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
[db := space openDatabase: 'erp'.

 '1. protoBaseST opens the database proto_db wrote, and asks its model' displayNl.
 before := (db snapshotAt: db history first) semanticSession.
 refBefore := before version at: 'ref'.
 ('   version ' , (before version at: 'number') printString , ', written by proto_db') displayNl.
 person := ask value: 'describe erp.Person' value: before value: refBefore value: 'describe'
   value: '{"type_name": "erp.Person"}'.
 ('   erp.Person: ' , (person at: 'meaning')) displayNl.
 ('     attributes: ' , (', ' join: (names value: person))) displayNl.
 check value: 'erp.Person has its five attributes' value: (names value: person)
   value: #('name' 'company' 'opportunities' 'quotes' 'orders').
 opportunity := ask value: 'describe erp.Opportunity' value: before value: refBefore value: 'describe'
   value: '{"type_name": "erp.Opportunity"}'.
 ('   erp.Opportunity: ' , (opportunity at: 'meaning')) displayNl.
 ('     attributes: ' , (', ' join: (names value: opportunity))) displayNl.
 check value: 'an opportunity has an amount, a stage and an owner' value: ((#('amount' 'stage' 'owner')
   select: [:n | (names value: opportunity) includes: n]) asArray) value: #('amount' 'stage' 'owner').
 pipeline := ask value: 'Ann''s pipeline' value: before value: refBefore value: 'query'
   value: '{"tree": {"from": ["extent", "erp.Opportunity"], "where": ["and", ["==", ["attr", "owner", "login"], ["const", "ann"]], ["!=", ["attr", "stage"], ["const", "lost"]]], "order_by": [[["attr", "number"], "asc"]], "select": ["number", "title", "stage", "amount"]}, "members": false}'.
 '   Ann''s pipeline, every deal of hers that is not lost:' displayNl.
 (pipeline at: 'rows') do: [:r | (row value: r value: #('number' 'stage' 'amount' 'title')) displayNl].
 check value: 'Ann''s pipeline is deals 1, 2 and 4' value: ((pipeline at: 'rows') asArray collect: [:row | row at: 'number'])
   value: #(1 2 4).
 total := ask value: 'Ann''s pipeline total' value: before value: refBefore value: 'query'
   value: '{"tree": {"from": ["extent", "erp.Opportunity"], "where": ["and", ["==", ["attr", "owner", "login"], ["const", "ann"]], ["!=", ["attr", "stage"], ["const", "lost"]]], "aggregate": ["sum", ["attr", "amount"]]}, "members": false}'.
 ('   its total: ' , (PBSemanticJson toJson: ((total at: 'rows') first at: 'sum'))) displayNl.
 check value: 'Ann''s pipeline totals 20000' value: (PBSemanticJson toJson: ((total at: 'rows') first at: 'sum')) value: '20000'.

 '2. Ann proposes a new type and an extension of erp.Person, as data' displayNl.
 ids := db run: [:t | | s |
   s := t semanticSession.
   { s proposeType: 'erp.SupportTicket' supertypes: #()
       elements: {
         PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Number' }.
         PBFieldDescriptor named: 'subject' type: 'str' with: { 'required' -> true. 'label' -> 'Subject' }.
         PBRelationDescriptor named: 'contact' target: 'erp.Person'
           with: { 'cardinality' -> 'many-to-one'. 'meaning' -> 'The contact who raised the ticket' } }
       entity: { 'meaning' -> 'A request for help that a contact at a customer company raises' }.
     s proposeExtensionOf: 'erp.Person'
       elements: { PBFieldDescriptor named: 'phone' type: 'str'
         with: { 'label' -> 'Phone'. 'meaning' -> 'The number to call the contact on'. 'sensitivity' -> 'personal' } }
       entity: nil }] attributedTo: ann.
 ('   proposed: ' , (', ' join: ids)) displayNl.
 proposed := (db snapshotAt: db history first) semanticSession.
 refProposed := proposed version at: 'ref'.
 ('   version ' , (proposed version at: 'number') printString , ': the proposals are stored, the model is unchanged')
   displayNl.
 check value: 'a proposal adds no type: the catalog, a map by type name, has no erp.SupportTicket'
   value: { (proposed catalog at: 'entities') isKindOf: PBItemMap.
     (proposed catalog at: 'entities') includesKey: 'erp.Person'.
     (proposed catalog at: 'entities') includesKey: 'erp.SupportTicket' }
   value: { true. true. false }.
 pending := ask value: 'describe erp.Person, proposed' value: proposed value: refProposed value: 'describe'
   value: '{"type_name": "erp.Person"}'.
 ('   erp.Person: ' , (', ' join: (names value: pending))) displayNl.
 check value: 'a proposal adds no field: erp.Person has no phone yet' value: (names value: pending)
   value: #('name' 'company' 'opportunities' 'quotes' 'orders').

 '3. The reviewer accepts both, and the support desk records three tickets' displayNl.
 db run: [:t | | s contact lena omar |
   s := t semanticSession.
   ids do: [:id | s accept: id reason: 'the support desk needs it'].
   contact := [:name | ((s query: (PBItemMap new at: 'from' put: #('extent' 'erp.Person');
       at: 'where' put: { '=='. #('attr' 'name'). { 'const'. name } }; yourself) members: true) at: 'members') first].
   lena := contact value: 'Lena Ruiz'.
   omar := contact value: 'Omar Diaz'.
   s create: 'erp.SupportTicket' with: { 'number' -> 1. 'subject' -> 'An invoice shows the old address'. 'contact' -> lena }.
   s create: 'erp.SupportTicket' with: { 'number' -> 2. 'subject' -> 'A delivery is late'. 'contact' -> lena }.
   s create: 'erp.SupportTicket' with: { 'number' -> 3. 'subject' -> 'A second contact for the account'. 'contact' -> omar }.
   s update: lena entity with: { 'phone' -> '+54 341 555 0100' }] attributedTo: reviewer.
 '   accepted both; three tickets created; Lena Ruiz''s phone recorded' displayNl.

 '4. protoBaseST asks the model again, at the new version' displayNl.
 after := (db snapshotAt: db history first) semanticSession.
 refAfter := after version at: 'ref'.
 ('   version ' , (after version at: 'number') printString) displayNl.
 check value: 'the two transactions made two versions' value: (after version at: 'number') - (before version at: 'number')
   value: 2.
 ticket := ask value: 'describe erp.SupportTicket' value: after value: refAfter value: 'describe'
   value: '{"type_name": "erp.SupportTicket"}'.
 ('   erp.SupportTicket: ' , (ticket at: 'meaning')) displayNl.
 ('     attributes: ' , (', ' join: (names value: ticket))) displayNl.
 ('     provenance: ' , (', ' join: (ticket at: 'provenance') asArray)) displayNl.
 check value: 'the new type has a number, a subject and a contact' value: (names value: ticket)
   value: #('number' 'subject' 'contact').
 check value: 'it comes from the data module and the accepted statement' value: (ticket at: 'provenance') asArray first
   value: 'data:data'.
 extended := ask value: 'describe erp.Person, extended' value: after value: refAfter value: 'describe'
   value: '{"type_name": "erp.Person"}'.
 ('   erp.Person now: ' , (', ' join: (names value: extended))) displayNl.
 check value: 'erp.Person gained the phone field' value: (names value: extended)
   value: #('name' 'company' 'opportunities' 'quotes' 'phone' 'orders').
 tickets := ask value: 'the tickets' value: after value: refAfter value: 'query'
   value: '{"tree": ' , ticketTree , ', "members": true}'.
 '   the tickets:' displayNl.
 (tickets at: 'rows') do: [:r | (row value: r value: #('number' 'subject')) displayNl].
 check value: 'three tickets, numbered 1 to 3' value: ((tickets at: 'rows') asArray collect: [:row | row at: 'number'])
   value: #(1 2 3).
 check value: 'their subjects, at this version' value: ((tickets at: 'rows') asArray collect: [:r | r at: 'subject'])
   value: #('An invoice shows the old address' 'A delivery is late' 'A second contact for the account').
 types := ask value: 'the type of each ticket' value: after value: refAfter value: 'type_of'
   value: '{"tree": ' , ticketTree , '}'.
 ('   the type of each, asked of the session: ' , (', ' join: types)) displayNl.
 check value: 'each is an erp.SupportTicket' value: types asArray value: (Array new: 3 withAll: 'erp.SupportTicket').
 lenaCount := ask value: 'Lena''s tickets' value: after value: refAfter value: 'query'
   value: '{"tree": {"from": ["extent", "erp.SupportTicket"], "where": ["==", ["attr", "contact", "name"], ["const", "Lena Ruiz"]], "aggregate": ["count"]}, "members": false}'.
 ('   tickets Lena Ruiz raised: ' , ((lenaCount at: 'rows') first at: 'count') printString) displayNl.
 check value: 'Lena raised two' value: ((lenaCount at: 'rows') first at: 'count') value: 2.
 phones := ask value: 'the contacts with a phone' value: after value: refAfter value: 'query'
   value: '{"tree": {"from": ["extent", "erp.Person"], "where": ["!=", ["attr", "phone"], ["const", null]], "select": ["name", "phone"]}, "members": false}'.
 '   the contacts with a phone:' displayNl.
 (phones at: 'rows') do: [:r | (row value: r value: #('name' 'phone')) displayNl].
 check value: 'only Lena has one' value: ((phones at: 'rows') asArray collect: [:row | row at: 'name']) value: #('Lena Ruiz').

 '5. The reviewer evolves the model: a ticket''s subject is renamed to title' displayNl.
 db run: [:t | | s |
   s := t semanticSession.
   s accept: (s proposeMigration: 'rename' about: 'erp.SupportTicket.subject' to: { 'name' -> 'title' }
       conversion: nil reason: 'the support desk calls it a title')
     reason: 'agreed with the support desk'] attributedTo: reviewer.
 evolved := (db snapshotAt: db history first) semanticSession.
 refEvolved := evolved version at: 'ref'.
 ('   version ' , (evolved version at: 'number') printString , ': the rename is accepted; no ticket was rewritten')
   displayNl.
 check value: 'the migration is one more version' value: (evolved version at: 'number') - (after version at: 'number')
   value: 1.
 check value: 'every stored ticket still holds subject, and no title: the read converts it'
   value: ((((evolved query: (PBItemMap new at: 'from' put: #('extent' 'erp.SupportTicket'); yourself) members: true)
       at: 'members') asArray collect: [:v | | names |
         names := ((db snapshotAt: db history first) getMutable: v entity name) attributeNames.
         { names includes: 'subject'. names includes: 'title' }]) asSet asArray)
   value: { { true. false } }.
 renamed := ask value: 'describe erp.SupportTicket, renamed' value: evolved value: refEvolved value: 'describe'
   value: '{"type_name": "erp.SupportTicket"}'.
 ('   erp.SupportTicket now: ' , (', ' join: (names value: renamed))) displayNl.
 check value: 'the ticket has a title, and no subject' value: (names value: renamed) value: #('number' 'title' 'contact').
 retitled := ask value: 'the tickets, by title' value: evolved value: refEvolved value: 'query'
   value: '{"tree": {"from": ["extent", "erp.SupportTicket"], "order_by": [[["attr", "number"], "asc"]], "select": ["number", "title"]}, "members": false}'.
 '   the tickets, read at the new version:' displayNl.
 (retitled at: 'rows') do: [:r | (row value: r value: #('number' 'title')) displayNl].
 check value: 'each stored subject reads as its title, the tickets as the version before listed them'
   value: ((retitled at: 'rows') asArray collect: [:r | r at: 'title'])
   value: #('An invoice shows the old address' 'A delivery is late' 'A second contact for the account')]
  ensure: [space close].

(dir , '/requests.jsonl') asFileReference contents: requests contents.
(dir , '/st.jsonl') asFileReference contents: outcomes contents.
('   recorded ' , (requests contents lines reject: [:l | l isEmpty]) size printString , ' questions with their answers in '
  , dir) displayNl.
failed = 0
  ifTrue: [('g6 demo ok (' , checks printString , ' checks)') displayNl]
  ifFalse: [('g6 demo FAILED (' , failed printString , ' of ' , checks printString , ' checks)') displayNl.
    Smalltalk exit: 1].
