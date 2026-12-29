"EXPECT: ok 5"
"A stored key value that holds an atom counts as changed (phase 5, Task 19 fix round 1; rc6 constraints.py
 _same and _no_atom, :685-699): rc6 refuses to tokenize an atom inside a value (_no_atom) and _same catches that as
 changed, so the checks an unchanged key would skip run again. protoBaseST's PBConstraints same:as: answers the
 same (the rc6 side: the probe same_atoms of tests/interop/py_rc6_refusal_probes.py); before the fix every atom had
 one exact token, so two tuples of different atoms compared the same."
Import from: 'protobase'.
Import from: '_check'.

| c d1 d2 t1 t1b t2 old new |
c := Check new.
d1 := PBDictionary new.
d2 := PBDictionary new.
t1 := PBTuple withAll: { d1 }.
t1b := PBTuple withAll: { d1 }.
t2 := PBTuple withAll: { d2 }.
c that: 'a tuple of an atom is the same object as itself' isTrue: (PBConstraints same: t1 as: t1).
c that: 'two tuples of different atoms count as changed' isTrue: (PBConstraints same: t1 as: t2) not.
c that: 'two tuples of one atom count as changed' isTrue: (PBConstraints same: t1 as: t1b) not.
c that: 'equal plain tuples are the same' isTrue: (PBConstraints same: (PBTuple withAll: #(1 2)) as: (PBTuple withAll: #(1 2))).
old := Dictionary new. old at: 'k' put: t1.
new := Dictionary new. new at: 'k' put: t1b.
c that: 'a key holding an atom changed' isTrue: (PBConstraints changed: #('k') old: old new: new).
c report displayNl.
