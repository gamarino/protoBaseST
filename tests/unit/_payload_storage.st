"_payload_storage.st: a storage double for the unit tests (a helper: the runner never runs files whose
 name starts with _).

  OnePayloadStorage payload: aByteArray   a storage whose every load answers the envelope of that
                                          payload (PBAtomEnvelope decode:expecting:, checked against
                                          the expected tag), whatever the pointer
  aStorage loads                          the number of loadAt:expecting: sent to it

The double of a file with no segment bytes of its own; a test of real segments uses PBFileStorage."
Import from: 'protobase'.

Object subclass: #OnePayloadStorage instanceVariableNames: 'payload loads'.
OnePayloadStorage class >> payload: aByteArray
  ^ self new setPayload: aByteArray.
OnePayloadStorage >> setPayload: aByteArray
  payload := aByteArray.
  loads := 0.
OnePayloadStorage >> loads
  ^ loads.
OnePayloadStorage >> loadAt: aPointer expecting: aTag
  loads := loads + 1.
  ^ PBAtomEnvelope decode: payload expecting: aTag.
OnePayloadStorage >> loadAt: aPointer expecting: aTag within: aChain
  ^ self loadAt: aPointer expecting: aTag.
