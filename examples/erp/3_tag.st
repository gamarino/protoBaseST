"Step 3, protoST: tag invoices from both languages at once.

  protost 3_tag.st <directory>

protoST opens a transaction, reads 'tags' and tags invoice 1003. Before it commits, a Python
process (3_tag_peer.py) tags invoice 1010 the same way and commits. protoST's commit then
composes: 'tags' is a linked dictionary, the key it wrote (1003) was not changed by the peer, so its
intention is reapplied on the version the peer committed, and both tags survive with no retry (proto_db
rc6 R34; protoBaseST phase 4, Task 9). A peer that tagged 1003 too would make it conflict on that key,
and run: would retry.

The order is the one of plan call C12, fixed by construction: protoST opens its transaction,
the peer runs to completion (it commits), and only then does protoST commit. Nothing depends
on timing. The peer is found through STPATH (<repo>/src, as for every protoBaseST program) and
run with $PY, python3 when unset; that interpreter must see ProtoBase (tests/interop/env.sh)."
Import from: 'protobase'.
Import from: 'erp_model'.

| directory repo python space db peer tags attempts |
directory := Smalltalk arguments at: 1.
repo := ((Smalltalk getenv: 'STPATH') subStrings: ':')
    detect: [:each | (each asFileReference / 'protobase.st') exists]
    ifNone: [^ Error signal: 'STPATH has no directory that holds protobase.st'].
python := (Smalltalk getenv: 'PY') ifNil: ['python3'].
space := PBObjectSpace storage: (PBFileStorage path: directory).
db := space openDatabase: 'erp'.

attempts := 0.
db run: [:tr |
    attempts := attempts + 1.
    tr setRootObject: 'tags' value: ((tr getRootObject: 'tags') setAt: 1003 value: 'disputed').
    attempts = 1 ifTrue: [
        peer := OSProcess run: python arguments: { (repo asFileReference parent / 'examples' / 'erp' / '3_tag_peer.py') pathString. directory }.
        peer exitCode = 0 ifFalse: [^ Error signal: 'the Python peer failed: ' , peer output]]].
attempts = 1 ifFalse: [^ Error signal: 'expected no retry, ran ' , attempts printString , ' attempts'].

tags := (db snapshotAt: db history first) getRootObject: 'tags'.
((tags getAt: 1003) = 'disputed' and: [(tags getAt: 1010) = 'urgent'])
    ifFalse: [^ Error signal: 'a tag was lost'].
space close.
