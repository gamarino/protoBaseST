"EXPECT: merge indexed ok (10 checks)"
"Two writers of an indexed root. Quoted by docs/queries.md, 'Writes onto an indexed root'.

 Two transactions each read the root 'people', which holds 600 people indexed by city, and add one
 person. The mutators maintain each version's index in the caller. The two writers wrote different
 keys, so they compose (proto_db rc6 R34): the second commit's intentions are reapplied on the version
 the first published, its index maintained from the keys its preparation computed in the caller (R24),
 so both people are there and the index equals a scan. Until protoBaseST's phase 4 the example wrote
 both people blind and the commit merged them; proto_db rc6 retired that merge (R11), and so did
 protoBaseST; until its Task 13 the second commit conflicted on the whole root.
 Two transactions that each create the same root with an index are two creations of one root: the
 second commit is PBConflictError.

 Run it: STPATH=<repository>/src protost merge_indexed.st"
Import from: 'protobase'.
Import from: '../tutorial/_lesson'.

| lesson dir space db cities inOslo mine theirs people one two |
lesson := Lesson named: 'merge indexed'.
dir := FileSystem temp / ('pbst-queries-merge-' , Smalltalk pid printString).
dir deleteAll.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'people'.
cities := #('Lima' 'Oslo' 'Paris' 'Rome').
db newTransactionDo: [:t |
    | ps |
    ps := t newDictionary.
    0 to: 599 do: [:i |
        ps := ps setAt: i value: (t newObject: { 'name' -> ('person' , i printString). 'city' -> (cities at: i \\ 4 + 1) })].
    t setRootObject: 'people' value: (ps addIndex: (PBEqualityIndex name: 'by_city' path: 'city'))].
inOslo := [:ps | ((PBQuery from: ps) where: ((PBField path: 'city') eq: 'Oslo')) count].
lesson check: 'the indexed root holds 150 people in Oslo' is: (inOslo value: (db newTransaction getRootObject: 'people')) equals: 150.

mine := db newTransaction.
theirs := db newTransaction.
mine setRootObject: 'people' value: ((mine getRootObject: 'people')
    setAt: 700 value: (mine newObject: { 'name' -> 'person700'. 'city' -> 'Oslo' })).
theirs setRootObject: 'people' value: ((theirs getRootObject: 'people')
    setAt: 701 value: (theirs newObject: { 'name' -> 'person701'. 'city' -> 'Oslo' })).
mine commit.
lesson check: 'the second writer composes: its intentions are reapplied'
    is: ([theirs commit. 'committed'] on: PBConflictError do: [:e | e unit kindName]) equals: 'committed'.
people := db newTransaction getRootObject: 'people'.
lesson check: 'both people are there, and the index counts them' is: (inOslo value: people) equals: 152.
lesson check: 'the new version keeps its index' is: people indexNames equals: #('by_city').
lesson check: 'and the index equals a scan'
    is: ([people validate. 'clean'] on: PBCorruptionError do: [:e | e messageText]) equals: 'clean'.
lesson check: 'every element is there' is: people count equals: 602.
lesson check: 'the lookup is answered by the index'
    is: (((PBQuery from: people) where: ((PBField path: 'city') eq: 'Oslo')) explain at: 'plan') equals: 'IndexLookup'.

one := db newTransaction.
two := db newTransaction.
one setRootObject: 'tags' value: (one newDictionary addIndex: (PBEqualityIndex name: 'by_tag' path: 'tag')).
two setRootObject: 'tags' value: (two newDictionary addIndex: (PBEqualityIndex name: 'by_tag' path: 'tag')).
one commit.
lesson check: 'the second creation of the same root is a conflict'
    signals: PBConflictError containing: 'tags' during: [two commit].
lesson check: 'the first one stands' is: (db newTransaction getRootObject: 'tags') indexNames equals: #('by_tag').
lesson check: 'and the people were not touched' is: (db newTransaction getRootObject: 'people') count equals: 602.

space close.
dir deleteAll.
lesson finish.
