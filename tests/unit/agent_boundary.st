"EXPECT: ok 9"
"The agent boundary (rc6's _boundary, proto_db/agent/operations.py:181-213) catches every failure of an agent
 operation, not only a PBDBError: a failure that is not an evaluation failure keeps its class, but its message names
 only the operation and the kind (rc6's _content_free), since it may hold stored data (Review Focus 5). The text is
 rc6's template, which tests/unit/agent_fail_closed.st compares whole with rc6's recorded answer for a corruption.
 Here the failures are not PBDBErrors: a plain Error and a MessageNotUnderstood whose messages carry the stored
 marker SNTNL, as damaged data or a storage error of protoST would. An evaluation failure still passes unchanged."

Import from: 'protobase'.
Import from: '_check'.

| c caught withheld |
c := Check new.
withheld := '; the message is withheld from agents, since it may hold stored data (the operator''s log '
  , '''proto_db.agent'' has it)'.

caught := [PBAgentRead boundary: 'describe' do: [Error new signal: 'stored value SNTNL']. nil]
  on: Error do: [:e | e return: e].
c that: 'a plain Error is caught at the boundary' isTrue: caught notNil.
c that: 'a plain Error keeps its class' is: caught class equals: Error.
c that: 'a plain Error''s message is withheld' is: caught messageText
  equals: 'describe failed: Error' , withheld.

caught := [PBAgentRead boundary: 'query' do: [(Array with: 'SNTNL') frobnicateTheStoredValue]. nil]
  on: Error do: [:e | e return: e].
c that: 'a MessageNotUnderstood is caught at the boundary' isTrue: caught notNil.
c that: 'a MessageNotUnderstood keeps its class' is: caught class equals: MessageNotUnderstood.
c that: 'a MessageNotUnderstood''s message is withheld' is: caught messageText
  equals: 'query failed: MessageNotUnderstood' , withheld.
c that: 'no withheld message holds the stored marker' isTrue: (caught messageText includesSubstring: 'SNTNL') not.

caught := [PBAgentRead boundary: 'query' do: [PBValidationError signal: 'Evaluating x failed']. nil]
  on: Error do: [:e | e return: e].
c that: 'an evaluation failure passes unchanged' is: caught messageText equals: 'Evaluating x failed'.

caught := [PBAgentRead boundary: 'query' do: [PBCorruptionError signal: 'damaged SNTNL']. nil]
  on: Error do: [:e | e return: e].
c that: 'a corruption keeps its class and is withheld as before' is: { caught class. caught messageText }
  equals: { PBCorruptionError. 'query failed: ProtoCorruptionError' , withheld }.
c report displayNl.
