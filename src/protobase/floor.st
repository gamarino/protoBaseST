"-- floor.st: the protoST floor of protoBaseST, checked when the package loads --

protoBaseST 0.7.0 needs protoST 0.20.0 (with protoIO 0.8.0; README, Requirements; decisions P5-50 and V-33). On an
older protoST it does not fail at once with a word naming the cause: below 0.20.0 there are no value collections
(ValueSequence, ValueMap, ValueSet) and no value classes (valueSubclass:), of which the verified catalog model is
made (itemmap.st, PBCatalogModel valueOf:, decision V-30); below 0.19.1 an ensure: cleanup that
returns or raises after a normal exit runs twice (a commit in an ensure: block would be attempted twice),
and JSON parse: answers a Float rounded at every step, so a semantic value read from JSON differs from
rc6's json.loads; below 0.19.0 the purity and root-held
scopes (preconditions.st, decision P4-100) find no ScopedValue; below 0.18.0 read_data_file
(modules/base.st) cannot open a data file without blocking nor check the open file (BinaryFile >>
stat, realPath, isSameFileAs:); the TCP sender's write timeout asks ConnectionTimedOut for
bytesWritten, which protoST 0.16.0 does not answer, and a frame is then dropped without a word
naming the cause; below 0.15.0 the first vector score signals MessageNotUnderstood; below 0.17.0
the write-once publishers' compareAndSet:from:to: is not understood. So the floor
is checked once, when this module loads: Import from: 'protobase' imports it right after the
errors, before any other module, and the modules that need the floor (itemmap, cluster/transport,
vectors) import it too. A protoST below the floor makes the import signal PBNotSupportedError
naming the floor and every missing capability, so nothing of protoBaseST runs on it.

The check probes capabilities, not version strings: each probe asks whether the protoST running
answers a message protoBaseST sends, or behaves as protoBaseST relies on, and names the release that
brought it. A protoST that reports any version but lacks one of them is refused; one that has them all
passes. The floor is the release that brought the newest capability protoBaseST uses, 0.20.0 (decision V-33,
which replaces P5-50's 0.19.3). No probe opens a file or signals.

The class keeps no state."

Import from: 'protobase/errors'.

Object subclass: #PBFloor.
PBFloor comment: 'The protoST floor of protoBaseST (0.20.0, with protoIO 0.8.0), checked when the package loads (check). Class side only; no state.'.

"The requirement the refusal states, word for word."
PBFloor class >> requirement
  ^ 'protoBaseST 0.7.0 requires protoST 0.20.0 or later (protoIO 0.8.0)'.

"The probe of ensure: run once (protoST 0.19.1): a cleanup that returns (^) after the receiver block ended
 normally. Before 0.19.1 the primitive took that return for an abnormal exit of the receiver block and ran the
 cleanup a second time. aBox is { receiver runs. cleanup runs }; answers aBox."
PBFloor class >> _ensureOnce: aBox
  [aBox at: 1 put: (aBox at: 1) + 1] ensure: [aBox at: 2 put: (aBox at: 2) + 1. ^ aBox].
  ^ aBox.

"Whether this protoST runs an ensure: cleanup once when it returns after a normal exit."
PBFloor class >> ensureRunsOnce
  ^ (self _ensureOnce: (Array with: 0 with: 0)) = #(1 1).

"Whether this protoST's JSON parse: answers the correctly rounded Float of a number literal (protoST 0.19.1), the
 one the literal reads as in source and Python's json.loads answers: 1.5e300 and the subnormal 5e-324."
PBFloor class >> jsonFloatsRounded
  | json |
  "The json module is imported here, where the probe reads with it (re-review R4: no class variable holds it)."
  json := (Import from: 'json') JSON.
  ^ (json parse: '1.5e300') = 1.5e300 and: [(json parse: '5e-324') = 5e-324].

"The capabilities the floor guarantees, as an Array of { description. block answering whether
 this protoST has it }. A global missing altogether (an older protoST) is a missing capability,
 never an error of the probe. The open option is probed by asking BinaryFile class >> options, the list
 open:options: itself checks every option against (protoST 0.17.6 answers it without #nonBlocking); no
 probe opens a file or signals."
PBFloor class >> probes
  | float timedOut scoped binary sequence map set |
  sequence := Smalltalk at: #ValueSequence ifAbsent: [nil].
  map := Smalltalk at: #ValueMap ifAbsent: [nil].
  set := Smalltalk at: #ValueSet ifAbsent: [nil].
  float := Smalltalk at: #Float ifAbsent: [nil].
  timedOut := Smalltalk at: #ConnectionTimedOut ifAbsent: [nil].
  scoped := Smalltalk at: #ScopedValue ifAbsent: [nil].
  binary := Smalltalk at: #BinaryFile ifAbsent: [nil].
  ^ {
    { 'ValueSequence, ValueMap and ValueSet (protoST 0.20.0)'.
      [(sequence notNil and: [sequence canUnderstand: #withAt:put:])
        and: [(map notNil and: [map canUnderstand: #withAt:put:]) and: [set notNil and: [set canUnderstand: #with:]]]] }.
    { 'Object class >> valueSubclass:instanceVariableNames: (protoST 0.20.0)'.
      [Object respondsTo: #valueSubclass:instanceVariableNames:] }.
    { 'ensure: runs a cleanup that returns after a normal exit once (protoST 0.19.1)'.
      [self ensureRunsOnce] }.
    { 'JSON parse: answers correctly rounded Floats (protoST 0.19.1)'.
      [self jsonFloatsRounded] }.
    { 'ScopedValue class >> default:, ScopedValue >> value:during: and value (protoST 0.19.0)'.
      [scoped notNil and: [(scoped respondsTo: #default:)
        and: [(scoped canUnderstand: #value:during:) and: [scoped canUnderstand: #value]]]] }.
    { 'BinaryFile >> stat (protoST 0.18.0)'.
      [binary notNil and: [binary canUnderstand: #stat]] }.
    { 'BinaryFile >> realPath (protoST 0.18.0)'.
      [binary notNil and: [binary canUnderstand: #realPath]] }.
    { 'BinaryFile >> isSameFileAs: (protoST 0.18.0)'.
      [binary notNil and: [binary canUnderstand: #isSameFileAs:]] }.
    { 'BinaryFile class >> options with #nonBlocking (protoST 0.18.0)'.
      [binary notNil and: [(binary respondsTo: #options) and: [binary options includes: #nonBlocking]]] }.
    { 'Object >> compareAndSet:from:to: (protoST 0.17.0)'.
      [Object canUnderstand: #compareAndSet:from:to:] }.
    { 'ConnectionTimedOut >> bytesWritten (protoST 0.16.1, protoIO 0.7.1)'.
      [timedOut notNil and: [timedOut canUnderstand: #bytesWritten]] }.
    { 'Float class >> fsum: (protoST 0.15.0)'.
      [float notNil and: [float respondsTo: #fsum:]] }.
    { 'Float class >> fsumOfProducts:with: (protoST 0.15.0)'.
      [float notNil and: [float respondsTo: #fsumOfProducts:with:]] }.
    { 'Float class >> fsumOfSquaredDifferences:with: (protoST 0.15.0)'.
      [float notNil and: [float respondsTo: #fsumOfSquaredDifferences:with:]] }.
    { 'Float class >> fsumOfPowSquaredDifferences:with: (protoST 0.16.0)'.
      [float notNil and: [float respondsTo: #fsumOfPowSquaredDifferences:with:]] } }.

"The descriptions of the probes this protoST fails, in the order of probes; empty on the floor
 or above it."
PBFloor class >> missing
  ^ (self probes reject: [:each | (each at: 2) value == true]) collect: [:each | each at: 1].

"The text of the refusal for anArray of missing capabilities (descriptions)."
PBFloor class >> refusalFor: anArray
  | stream |
  stream := WriteStream on: String new.
  stream nextPutAll: self requirement; nextPutAll: '; this protoST lacks '.
  anArray doWithIndex: [:each :i |
    i > 1 ifTrue: [stream nextPutAll: ', '].
    stream nextPutAll: each].
  stream nextPutAll: '. Build protoST 0.20.0 or later against protoIO 0.8.0 (README, Requirements).'.
  ^ stream contents.

"Answers true on the floor or above it; else signals PBNotSupportedError with refusalFor: of what
 is missing. Runs when the module loads."
PBFloor class >> check
  | missing |
  missing := self missing.
  missing isEmpty ifFalse: [^ PBNotSupportedError signal: (self refusalFor: missing)].
  ^ true.

PBFloor check.
