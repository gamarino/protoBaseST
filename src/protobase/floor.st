"-- floor.st: the protoST floor of protoBaseST, checked when the package loads --

protoBaseST 0.5.0 needs protoST 0.19.0 (with protoIO 0.8.0; README, Requirements). On an older
protoST it does not fail at once with a word naming the cause: below 0.19.0 the purity and root-held
scopes (preconditions.st, decision P4-99) find no ScopedValue; below 0.18.0 read_data_file
(modules/base.st) cannot open a data file without blocking nor check the open file (BinaryFile >>
stat, realPath, isSameFileAs:); the TCP sender's write timeout asks ConnectionTimedOut for
bytesWritten, which protoST 0.16.0 does not answer, and a frame is then dropped without a word
naming the cause; below 0.15.0 the first vector score signals MessageNotUnderstood; below 0.17.0
the write-once publishers' compareAndSet:from:to: is not understood. So the floor
is checked once, when this module loads: Import from: 'protobase' imports it right after the
errors, before any other module, and the modules that need the floor (cluster/transport,
vectors) import it too. A protoST below the floor makes the import signal PBNotSupportedError
naming the floor and every missing capability, so nothing of protoBaseST runs on it.

The check probes capabilities, not version strings: each probe asks whether the protoST running
answers a message protoBaseST sends, and names the release that brought it. A protoST that
reports any version but lacks one of them is refused; one that has them all passes.

The class keeps no state."

Import from: 'protobase/errors'.

Object subclass: #PBFloor.
PBFloor comment: 'The protoST floor of protoBaseST (0.19.0, with protoIO 0.8.0), checked when the package loads (check). Class side only; no state.'.

"The requirement the refusal states, word for word."
PBFloor class >> requirement
  ^ 'protoBaseST 0.5.0 requires protoST 0.19.0 or later (protoIO 0.8.0)'.

"The capabilities the floor guarantees, as an Array of { description. block answering whether
 this protoST has it }. A global missing altogether (an older protoST) is a missing capability,
 never an error of the probe. The open option is probed by opening the working directory for reading
 with #(#read #nonBlocking) and closing it: a protoST that knows the option opens it, or refuses it with
 FileSystemError (a directory on Windows, an unreadable one); one that does not signals Error for the
 option before anything is opened."
PBFloor class >> probes
  | float timedOut scoped binary |
  float := Smalltalk at: #Float ifAbsent: [nil].
  timedOut := Smalltalk at: #ConnectionTimedOut ifAbsent: [nil].
  scoped := Smalltalk at: #ScopedValue ifAbsent: [nil].
  binary := Smalltalk at: #BinaryFile ifAbsent: [nil].
  ^ {
    { 'ScopedValue class >> default:, ScopedValue >> value:during: and value (protoST 0.19.0)'.
      [scoped notNil and: [(scoped respondsTo: #default:)
        and: [(scoped canUnderstand: #value:during:) and: [scoped canUnderstand: #value]]]] }.
    { 'BinaryFile >> stat (protoST 0.18.0)'.
      [binary notNil and: [binary canUnderstand: #stat]] }.
    { 'BinaryFile >> realPath (protoST 0.18.0)'.
      [binary notNil and: [binary canUnderstand: #realPath]] }.
    { 'BinaryFile >> isSameFileAs: (protoST 0.18.0)'.
      [binary notNil and: [binary canUnderstand: #isSameFileAs:]] }.
    { 'BinaryFile class >> open:options: with #nonBlocking (protoST 0.18.0)'.
      [binary notNil and: [
        [(binary open: '.' options: #(#read #nonBlocking)) close. true]
          on: Error do: [:e | e return: (e isKindOf: FileSystemError)]]] }.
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
  stream nextPutAll: '. Build protoST 0.19.0 or later against protoIO 0.8.0 (README, Requirements).'.
  ^ stream contents.

"Answers true on the floor or above it; else signals PBNotSupportedError with refusalFor: of what
 is missing. Runs when the module loads."
PBFloor class >> check
  | missing |
  missing := self missing.
  missing isEmpty ifFalse: [^ PBNotSupportedError signal: (self refusalFor: missing)].
  ^ true.

PBFloor check.
