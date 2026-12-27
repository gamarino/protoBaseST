"-- attribution.st: building an attribution, the declared author of a commit (PBAttribution, catalog.st) --

An attribution (proto_db 2.0.0rc6 catalog.atoms.Attribution, decision D75; format 8, feature
semantic_evolution) names who made a commit, as its writer declares it (never authenticated): agent (who did
it), on_behalf_of (the agent responsible, when agent acts for someone else), activity (what produced the
commit) and source (where the data came from), each a non-empty String, agent required. PBAttribution is the
record type of catalog.st; this module adds its construction from what a caller declares, as rc6's
transactions._checked_attribution (transactions.py:598-607) checks it, and the one check that construction
shares with the read (PBAttribution >> asDictionary) and with the statements (PBStatements
attributionProblem:):

  PBAttribution agent: 'ann'                 an attribution of that agent alone
  PBAttribution fields: aCollection          an attribution of the fields aCollection: a Dictionary (a
                                             PBItemMap or a PBFrozenDict included) or an Array or
                                             OrderedCollection of Associations name -> value
  PBAttribution problemOf: aValue            what is wrong with aValue as the fields of an attribution, or
                                             nil (atoms.py attribution_problem, :518-532)

A malformed attribution is PBValidationError 'Invalid attribution: <problem>', with rc6's texts: a value that
is not a mapping ('an attribution is a mapping of [...], not a <type>': a String is a str, an Array or an
OrderedCollection of anything but Associations a list), a field it does not have ('an attribution has no
fields ...; its fields are [...]'), no agent ('an attribution names its agent'), a field whose value is not a
non-empty String ('the attribution fields [...] are not non-empty text'). Two Associations of one name are
refused too ('an attribution names the field <name> twice'; a Python mapping cannot hold them). The record is
unsaved; the commit that carries it is Task 6's (DatabaseRoot.attribution)."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/catalog'.

"An attribution of the agent aString alone (_checked_attribution({'agent': aString}))."
PBAttribution class >> agent: aString
  ^ self fields: (Dictionary new at: 'agent' put: aString; yourself).

"An attribution of the fields aCollection, checked as _checked_attribution checks them (problemOf:), then
 built as Attribution(**fields) (PBCatalogRecord class >> withFields:)."
PBAttribution class >> fields: aCollection
  | fields problem |
  fields := self _mapOf: aCollection.
  problem := self problemOf: fields.
  problem isNil ifFalse: [^ PBValidationError signal: 'Invalid attribution: ' , problem].
  ^ self withFields: (Dictionary new addAll: ((PBStatements _keysOf: fields) collect: [:name | name -> (fields at: name)]); yourself).

"What is wrong with aValue as the fields of an attribution, or nil (atoms.py attribution_problem): a mapping
 from names of attributionFields, agent among them, to non-empty Strings."
PBAttribution class >> problemOf: aValue
  | unknown bad |
  (PBStatements _isMap: aValue) ifFalse: [
    ^ 'an attribution is a mapping of ' , (PBStatements repr: self attributionFields) , ', not a '
      , (_PBCatalogBuild pyTypeName: aValue)].
  unknown := _PBNames sorted: (((PBStatements _keysOf: aValue) reject: [:name | self attributionFields includes: name])
    collect: [:name | PBStatements repr: name]) asArray.
  unknown isEmpty ifFalse: [
    ^ 'an attribution has no fields ' , (', ' join: unknown) , '; its fields are ' , (PBStatements repr: self attributionFields)].
  (aValue includesKey: 'agent') ifFalse: [^ 'an attribution names its agent'].
  bad := self attributionFields select: [:name |
    (aValue includesKey: name) and: [
      | value |
      value := aValue at: name.
      ((PBStatements _isText: value) and: [value notEmpty]) not]].
  bad isEmpty ifFalse: [^ 'the attribution fields ' , (PBStatements repr: bad asArray) , ' are not non-empty text'].
  ^ nil.

"aCollection as the mapping problemOf: reads: a mapping as it is; an Array or an OrderedCollection of
 Associations as a PBItemMap in its order (a name given twice refused); anything else as it is (problemOf:
 names its type)."
PBAttribution class >> _mapOf: aCollection
  | map |
  (aCollection isClassObject not and: [(aCollection isKindOf: Array) or: [aCollection isKindOf: OrderedCollection]])
    ifFalse: [^ aCollection].
  (aCollection notEmpty and: [aCollection allSatisfy: [:each | each isClassObject not and: [each isKindOf: Association]]])
    ifFalse: [^ aCollection].
  map := PBItemMap new.
  aCollection do: [:each |
    (map includesKey: each key) ifTrue: [
      ^ PBValidationError signal: 'Invalid attribution: an attribution names the field ' , (PBStatements repr: each key) , ' twice'].
    map at: each key put: each value].
  ^ map.
