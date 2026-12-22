"EXPECT: ok 4"
"The once-guards of two initialisers (findings 12b #6 and 13 M5 of the phase-3 final review): a PBReadContext built
 with nil parts, and a semantic session at no date with no verified model yet, refuse a second initialisation. Each
 had guarded itself by its own fields being nil, so nil arguments left it open; each is now one initialiser guarded
 by a flag (PBReadContext) or by the snapshot, never nil once set (PBSemanticSession)."

Import from: 'protobase'.
Import from: '_check'.

| c context session refusal |
c := Check new.
refusal := [:aBlock | [aBlock value. nil] on: PBUserError do: [:e | e return: e messageText]].
context := PBReadContext implicit: nil source: nil.
c that: 'a context with nil parts is not initialised again'
  is: (refusal value: [context _setImplicit: [:n | n] source: 3 periods: nil migrated: nil])
  equals: 'PBReadContext is immutable'.
c that: 'the context still has no source' is: context source equals: nil.
session := PBSemanticSession basicNew _setSnapshot: 7 validAt: nil verified: nil.
c that: 'a session at no date with no verified model is not initialised again'
  is: (refusal value: [session _setSnapshot: 8 validAt: 9 verified: 10])
  equals: 'PBSemanticSession is initialised once'.
c that: 'the session keeps its date' is: session validAt equals: nil.
c report displayNl.
