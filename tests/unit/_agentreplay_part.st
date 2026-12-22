"One part of agent_replay.st's replay, run as a process of its own (a helper, not a test: its name starts with an
 underscore): protost _agentreplay_part.st TREE FIRST LAST writes the answers of the recorded requests FIRST to
 LAST of the recording TREE to TREE/actual-FIRST.jsonl and prints 'answered N'. agent_replay.st runs the parts side
 by side: one process that replays the thousand calls of the agent set alone outgrows the runner's 600 s (its heap
 grows with every space it opens, and every collection after that takes longer)."
Import from: 'protobase'.
Import from: '_entityreplay'.
Import from: '_acmefixtures'.
Import from: '../conformance/_rc6_typed_args'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/erp_rules'.

| arguments replay first answered |
arguments := Smalltalk arguments.
replay := EntityReadReplay in: (arguments at: 1).
first := (arguments at: 2) asNumber.
[answered := replay writeActualFrom: first to: (arguments at: 3) asNumber
  into: (arguments at: 1) , '/actual-' , first printString , '.jsonl']
  ensure: [replay close].
('answered ' , answered printString) displayNl.
