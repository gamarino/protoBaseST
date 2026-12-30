"EXPECT: ok 8"
"The version of the roots a cluster round builds (PBClusterRound >> _build:, _versionOver:; phase 4, Task 19,
 R63), and its one refusal. Before Task 19 the round refused every base above format 4 (Task 8); now it builds
 on any readable base and marks the root rootVersionOver: { the base's version. 4 }: 7 on a base of version 4
 or 7 and on the empty space, 8 on a base of version 8 (never lower than its base). The round is driven at
 _build: with a stub build (a base record, an entry, a stamp) and a storage that records any save. Once the
 coordinator recorded a refused persist (PBClusterCoordinator >> _refuseWrites:, a stub here: the persister
 found a root or segment above format 8), every build is refused, with the recorded text, and nothing is built
 or saved."
Import from: 'protobase'.
Import from: '_check'.

Object subclass: #StubStorage instanceVariableNames: 'saves'.
StubStorage >> init
  saves := Atom on: 0.
StubStorage >> save: aRoot
  saves swap: [:n | n + 1].
  ^ PBAtomPointer segment: (ByteArray withAll: ((1 to: 16) collect: [:i | 1])) offset: 26.
StubStorage >> saves
  ^ saves value.
"A stub writes no segment: the version of a segment of format-4 records (the round's read, PBFileStorage >>
 _pbWrittenVersion)."
StubStorage >> _pbWrittenVersion
  ^ PBFormat writeVersion.
Object subclass: #StubPublisher instanceVariableNames: 'asked'.
StubPublisher >> init
  asked := Atom on: 0.
StubPublisher >> _build: aToken on: aRecord stamp: aStamp
  asked swap: [:n | n + 1].
  ^ nil.
StubPublisher >> asked
  ^ asked value.
Object subclass: #StubBuild instanceVariableNames: 'record'.
StubBuild >> record: aRecord
  record := aRecord.
StubBuild >> record
  ^ record.
StubBuild >> entry
  ^ self.
StubBuild >> token
  ^ self.
StubBuild >> isConfirmation
  ^ false.
StubBuild >> stamp
  ^ { 7. 3 }.
StubBuild >> base
  ^ self.
Object subclass: #StubCoordinator instanceVariableNames: 'refusal'.
StubCoordinator >> refuse: aString
  refusal := aString.
StubCoordinator >> _writeRefusal
  ^ refusal.
PBClusterRound subclass: #StubRound instanceVariableNames: 'stubStorage'.
StubRound >> setStorage: aStorage publisher: aPublisher coordinator: aCoordinator
  stubStorage := aStorage.
  publisher := aPublisher.
  coordinator := aCoordinator.
StubRound >> storage
  ^ stubStorage.

| c storage publisher round build rec coordinator |
c := Check new.
storage := StubStorage new init; yourself.
publisher := StubPublisher new init; yourself.
round := StubRound basicNew.
coordinator := StubCoordinator new.
round setStorage: storage publisher: publisher coordinator: coordinator.
rec := [:v | PBRootRecord _version: v segment: (ByteArray withAll: ((1 to: 16) collect: [:i | 2])) offset: 26 epoch: 3].
build := [:v | StubBuild new record: (v isNil ifTrue: [nil] ifFalse: [rec value: v]); yourself].
c that: 'a base of version 7 builds a root of version 7' is: (round _build: (build value: 7)) record version equals: 7.
c that: 'a base of version 8 builds a root of version 8' is: (round _build: (build value: 8)) record version equals: 8.
c that: 'a base of version 4 builds a root of version 7' is: (round _build: (build value: 4)) record version equals: 7.
c that: 'the empty space builds a root of version 7' is: (round _build: (build value: nil)) record version equals: 7.
c that: 'the root is the saved pointer, labelled and stamped' is: ([:r | { r label. r record epoch. r record offset } ]
  value: (round _build: (build value: 4))) equals: #(7 3 26).
c that: 'every base reached the publisher and the storage' is: { publisher asked. storage saves } equals: #(5 5).
coordinator refuse: 'The root of this space is of format version 9, which this version does not read'.
c that: 'after a refused persist, a build is refused with the recorded text' signals: PBNotSupportedError
  containing: 'format version 9, which this version does not read' during: [round _build: (build value: 4)].
c that: 'and nothing more was built or saved' is: { publisher asked. storage saves } equals: #(5 5).
c report displayNl.
