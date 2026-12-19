"EXPECT: ok 7"
"A cluster round never builds on a root above format 4 (PBClusterRound >> _build:). The persisted root
 another writer (proto_db) made version 7 is refound as the base of the first commit of a node with a
 fresh log: the build is refused with the text of PBFormat writeRefusalFor: before anything is built or
 saved. The round is driven at _build: with a stub build (a base record, an entry, a stamp) and a
 storage that records any save: the refusal saves nothing; a base of version 4 is built on (the stub
 publisher is asked), a confirmation builds nothing, and a base of version 8 is refused naming 8. Once the
 coordinator recorded a refused persist (PBClusterCoordinator >> _refuseWrites:, a stub here), a base of
 version 4 is refused too, with the recorded text, and nothing is built or saved."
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
build := [:v | StubBuild new record: (rec value: v); yourself].
c that: 'a base of version 7 is refused with the Task-8 text' signals: PBNotSupportedError containing: (PBFormat writeRefusalFor: 7) during: [
  round _build: (build value: 7)].
c that: 'a base of version 8 is refused naming 8' signals: PBNotSupportedError containing: (PBFormat writeRefusalFor: 8) during: [
  round _build: (build value: 8)].
c that: 'nothing was built or saved' is: { storage saves. publisher asked } equals: #(0 0).
c that: 'a base of version 4 is built on and saved' is: (round _build: (build value: 4)) class equals: PBLabeledRoot.
c that: 'the version-4 base reached the publisher and the storage' is: { publisher asked. storage saves } equals: #(1 1).
coordinator refuse: (PBFormat writeRefusalFor: 7).
c that: 'after a refused persist, a base of version 4 is refused with the recorded text' signals: PBNotSupportedError
  containing: (PBFormat writeRefusalFor: 7) during: [round _build: (build value: 4)].
c that: 'and nothing more was built or saved' is: { publisher asked. storage saves } equals: #(1 1).
c report displayNl.
