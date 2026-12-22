"EXPECT: ok 20"
"The agent boundary (rc6's _boundary, proto_db/agent/operations.py:181-213) catches every failure of an agent
 operation, not only a PBDBError: a failure that is not an evaluation failure keeps its class, but its message names
 only the operation and the kind (rc6's _content_free), since it may hold stored data (Review Focus 5). The text is
 rc6's template, which tests/unit/agent_fail_closed.st compares whole with rc6's recorded answer for a corruption.
 Here the failures are not PBDBErrors: a plain Error and a MessageNotUnderstood whose messages carry the stored
 marker SNTNL, as damaged data or a storage error of protoST would. An evaluation failure still passes unchanged.

 The parses inside the boundary catch only what rc6's do (findings N6, L202): the 'next' token's decode
 (binascii.Error, ValueError), a query's valid_at (ValueError) and a typed leaf of the agent's JSON (ValueError,
 InvalidOperation, binascii.Error) read a parse failure, the class Error itself, as no value; any other failure
 (here a MessageNotUnderstood the JSON parse or the date reader is made to raise) passes.

 The withheld error keeps the failure's code, as rc6's _content_free copies error.code (operations.py:208-209). The
 expected codes are rc6's, recorded with the rc6 venv by calling _content_free(e, 'query') (re-review item 5):
   explicit ProtoCorruptionError 30042   (ProtoCorruptionError('damaged SNTNL', code=30042))
   default ProtoCorruptionError 30000    (ProtoCorruptionError('damaged SNTNL'))
   zero ProtoUnexpectedError 0           (ProtoUnexpectedError('x SNTNL', code=0): an explicit 0 wins)
   plain RuntimeError <no code>          (RuntimeError('SNTNL'))
 A class that cannot carry the message (MuteError answers its own text) falls back to Error, as rc6 falls back to
 RuntimeError; a PBDBError's falls back to PBDBError, which keeps its code (re-review item 3)."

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
Error subclass: #MuteError.
MuteError >> messageText
  ^ 'a text of its own'.
PBCorruptionError subclass: #MuteCorruption.
MuteCorruption >> messageText
  ^ 'a text of its own'.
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

caught := [PBAgentRead boundary: 'query' do: [(PBCorruptionError new code: 30042; yourself) signal: 'damaged SNTNL']. nil]
  on: Error do: [:e | e return: e].
c that: 'rc6 _content_free: an explicit code is copied' is: { caught class. caught code }
  equals: { PBCorruptionError. 30042 }.
caught := [PBAgentRead boundary: 'query' do: [PBCorruptionError signal: 'damaged SNTNL']. nil]
  on: Error do: [:e | e return: e].
c that: 'rc6 _content_free: a default code is kept' is: caught code equals: 30000.
caught := [PBAgentRead boundary: 'query' do: [(PBUnexpectedError new code: 0; yourself) signal: 'x SNTNL']. nil]
  on: Error do: [:e | e return: e].
c that: 'rc6 _content_free: an explicit 0 is copied' is: { caught class. caught code } equals: { PBUnexpectedError. 0 }.
caught := [PBAgentRead boundary: 'describe' do: [MuteError new signal: 'stored value SNTNL']. nil]
  on: Error do: [:e | e return: e].
c that: 'a class that cannot carry the message falls back to Error' is: { caught class. caught messageText }
  equals: { Error. 'describe failed: MuteError' , withheld }.
caught := [PBAgentRead boundary: 'describe' do: [(MuteCorruption new code: 30042; yourself) signal: 'SNTNL']. nil]
  on: Error do: [:e | e return: e].
c that: 'a PBDBError that cannot carry the message falls back to PBDBError, keeping its code'
  is: { caught class. caught code. caught messageText }
  equals: { PBDBError. 30042. 'describe failed: MuteCorruption' , withheld }.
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
