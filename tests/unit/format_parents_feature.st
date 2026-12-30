"EXPECT: ok 4"
"The feature 'parents' of a record (format 5) follows the writer's own predicate (phase 5 fix wave, ledger line 55 of
 the Task 5 review). PBFormat featuresOf: used to ask whether an atom had persisted parents (nil or not), while the
 save writes the envelope key p only for a class that may carry parents and only when they are not empty
 (PBAtom >> _parentsToSave, rc6 Atom._save: parents = self._own_parents() if cls._parented else ()). An empty
 parents collection then counted 'parents' among the features of a record whose save writes none, and so a higher
 format version than the record's own. Both now read PBAtom >> _savesParents. No rc6 space is needed: the predicate
 is checked against the writer's own answer for the same atoms."
Import from: 'protobase'.
Import from: '_check'.

| c none empty some own |
c := Check new.
own := PBObject withAll: { 'n' -> 0 }.
none := PBObject withAll: { 'n' -> 1 }.
empty := PBEntityRecord typeName: 'x.Thing' state: (PBFrozenDict withAssociations: { 'n' -> 2 }) parents: (PBTuple withAll: #()).
some := PBObject withAll: { 'n' -> 3 } parents: { own }.
c that: 'an object without parents: no parents feature, and the save writes none'
  is: { (PBFormat featuresOf: none) includes: 'parents'. none _parentsToSave }
  equals: #(false nil).
c that: 'a record whose parents are an empty tuple: no parents feature, as the save writes none (the old predicate said parents)'
  is: { (PBFormat featuresOf: empty) includes: 'parents'. empty _parentsToSave }
  equals: #(false nil).
c that: 'an object with a parent: the parents feature, and the save writes that parent'
  is: { (PBFormat featuresOf: some) includes: 'parents'. some _parentsToSave size }
  equals: #(true 1).
c that: 'the format version follows: the empty-parents record is written at the version of a record without parents'
  is: (PBFormat versionOfFeatures: (PBFormat featuresOf: empty))
  equals: (PBFormat versionOfFeatures: (PBFormat featuresOf: none)).
c report displayNl.
