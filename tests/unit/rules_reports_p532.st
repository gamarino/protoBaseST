"EXPECT: ok 4"
"Decision P5-32 over the audits and rule statements (phase 5, Task 12 fix round 1): rc6 serialises the semantic
 operations of one transaction under its lock (transactions.py _add_audit_report takes self._lock, and
 _semantic_operation), so another thread's audit or rule_level proposal waits for the running operation;
 protoBaseST refuses it, never waits for it (docs/deviations.md). The order is made by futures, not by timing: the
 operation itself sends the competing call to an actor and waits for its answer, so the call always runs while the
 operation holds (statement_writes_p532.st's pattern).
   - inside an operation of the transaction (_semanticOperation:), another thread's audit: and its propose of a
     rule_level are refused with the P5-32 text, and nothing of them is recorded: the commit stores no audit report
     and no statement;
   - once the operation has returned, the same calls from another thread run, and the commit stores the audit's
     report and the proposal."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_rules'.

Object subclass: #RuleCompetitor.
"The call aBlock on the actor's thread: 'no error', or { the refusal's class name. its text }."
RuleCompetitor >> run: aBlock
  ^ [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }].

| c scratch tree space db tr s other opText answer stored ann |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/rules-reports-p532.XXXXXX' }) output trimSeparators.
other := [:aBlock | ((RuleCompetitor new asActor run: aBlock) waitWithin: 60000)].
opText := { #PBUserError. 'Another thread runs a semantic operation of this transaction; protoBaseST refuses a concurrent call rather than waiting for it (decision P5-32)' }.
ann := PBAttribution agent: 'ann'.

space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space newDatabase: 'erp'.
 db run: [:t | t installModule: 'erp_model'].
 db run: [:t | t installModule: 'erp_rules'].
 db run: [:t | | ts u p |
   ts := t semanticSession.
   u := ts create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann' }.
   p := ts create: 'erp.Person' with: { 'name' -> 'Bob' }.
   ts create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'Big'. 'amount' -> (Decimal fromString: '1000'). 'owner' -> u. 'contact' -> p }.
   ts create: 'erp.Opportunity' with: { 'number' -> 2. 'title' -> 'Zero'. 'amount' -> (Decimal fromString: '0'). 'owner' -> u. 'contact' -> p }]
   attributedTo: ann.

 "1. Inside an operation of the transaction."
 tr := db newTransactionAttributedTo: ann.
 s := tr semanticSession.
 tr _semanticOperation: [
   answer := { other value: [s audit: 'erp.Opportunity.positive_amount'].
     other value: [s propose: 'rule_level' about: 'erp.Opportunity.positive_amount' value: 'warned'] }].
 c that: 'P5-32: another thread''s audit: and rule_level proposal while an operation of the transaction runs are each refused with the P5-32 text, never waited for'
   is: answer equals: (Array new: 2 withAll: opText).
 tr commit.
 stored := db newTransaction semanticSession.
 c that: '... and nothing of them is recorded: the commit stores no audit report and no rule_level statement'
   is: { stored reports size. (stored statementsAbout: 'erp.Opportunity.positive_amount' kind: 'rule_level' status: nil) size }
   equals: #(0 0).

 "2. After the operation has returned, the same calls from another thread run and the commit stores them."
 tr := db newTransactionAttributedTo: ann.
 s := tr semanticSession.
 tr _semanticOperation: [s reports].
 answer := { other value: [s audit: 'erp.Opportunity.positive_amount'].
   other value: [s propose: 'rule_level' about: 'erp.Opportunity.positive_amount' value: 'warned'] }.
 c that: 'once the operation has returned, another thread''s audit: and rule_level proposal run'
   is: answer equals: #('no error' 'no error').
 tr commit.
 stored := db newTransaction semanticSession.
 c that: '... and the commit stores the audit''s report (two checked, one violator) and the proposal'
   is: { ((stored reports at: 'erp.Opportunity.positive_amount') at: 'checked').
     ((stored reports at: 'erp.Opportunity.positive_amount') at: 'violators') size.
     (stored statementsAbout: 'erp.Opportunity.positive_amount' kind: 'rule_level' status: nil) size }
   equals: #(2 1 1)]
  ensure: [space close].
c report displayNl.
