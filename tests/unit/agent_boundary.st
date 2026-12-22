"EXPECT: ok 15"
"The agent boundary (rc6's _boundary, proto_db/agent/operations.py:181-213) catches every failure of an agent
 operation, not only a PBDBError: a failure that is not an evaluation failure keeps its class, but its message names
 only the operation and the kind (rc6's _content_free), since it may hold stored data (Review Focus 5). The text is
 rc6's template, which tests/unit/agent_fail_closed.st compares whole with rc6's recorded answer for a corruption.
 Here the failures are not PBDBErrors: a plain Error and a MessageNotUnderstood whose messages carry the stored
 marker SNTNL, as damaged data or a storage error of protoST would. An evaluation failure still passes unchanged.

 The parses inside the boundary catch only what rc6's do (findings N6, L202): the 'next' token's decode
 (binascii.Error, ValueError), a query's valid_at (ValueError) and a typed leaf of the agent's JSON (ValueError,
 InvalidOperation, binascii.Error) read a parse failure, the class Error itself, as no value; any other failure
 (here a MessageNotUnderstood the JSON parse or the date reader is made to raise) passes."

Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/semjson'.

"The JSON parse and the date reader, made to fail with a MessageNotUnderstood on a marked text."
PBSemanticJson class >> jsonModule
  ^ ProbeJson.
PBSemanticJson class >> _readDate: aText
  aText = '2026-01-0X' ifTrue: [^ aText frobnicateTheDate].
  ^ CalendarDate year: (aText copyFrom: 1 to: 4) asNumber month: (aText copyFrom: 6 to: 7) asNumber
    day: (aText copyFrom: 9 to: 10) asNumber.
Object subclass: #ProbeJson.
ProbeJson class >> parse: aText
  aText = 'MNU' ifTrue: [^ aText frobnicateTheToken].
  ^ (Import from: 'json') JSON parse: aText.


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

c that: 'a token that is no base64 reads as no token' is: (PBAgentRead _tokenOf: '!!!!') equals: nil.
c that: 'a token whose JSON does not parse reads as no token'
  is: (PBAgentRead _tokenOf: 'abc' utf8Encoded base64Encoded) equals: nil.
caught := [PBAgentRead _tokenOf: 'MNU' utf8Encoded base64Encoded. nil] on: Error do: [:e | e return: e].
c that: 'any other failure of the token decode passes' is: caught class equals: MessageNotUnderstood.
c that: 'a valid_at that is no date reads as none' is: (PBAgentRead _instantOf: '2026-13-01' kind: 'date') equals: nil.
caught := [PBAgentRead _instantOf: '2026-01-0X' kind: 'date'. nil] on: Error do: [:e | e return: e].
c that: 'any other failure of the valid_at parse passes' is: caught class equals: MessageNotUnderstood.
caught := [PBSemanticJson fromJson: (Dictionary new at: 'date' put: '2026-01-0X'; yourself) kind: 'query'. nil]
  on: Error do: [:e | e return: e].
c that: 'any other failure of a typed leaf passes' is: caught class equals: MessageNotUnderstood.
c report displayNl.
