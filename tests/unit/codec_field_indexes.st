"EXPECT: ok 3"
"PBCodec's table of field indexes (the instance variables the codec's walks read under the root, through
 PBCodec _field:of:base:) is process-wide and set once when the module loads (decision P4-103, final review
 N7). Nothing may write it at run time: in src/protobase/codec.st only _initializeFieldIndexes assigns it or
 sends it a message other than at:ifAbsent:, the one read; no method answers it. (The assignment rule for every
 class variable is tests/unit/values_immutable.st's; this pins the table's contents too.)"
Import from: 'protobase'.
Import from: '_check'.
| c src lines method uses writers reads |
c := Check new.
src := (Check repo / 'src' / 'protobase' / 'codec.st') contents.
uses := OrderedCollection new.
method := nil.
src lines do: [:l |
  (l includesSubstring: ' >> ') ifTrue: [(l beginsWith: ' ') | (l beginsWith: '"') ifFalse: [method := l]].
  "The table's name, not the selector _initializeFieldIndexes that contains it."
  (((l copyReplaceAll: '_initializeFieldIndexes' with: '') includesSubstring: 'FieldIndexes')
      and: [(l beginsWith: 'Object subclass:') not]) ifTrue: [
    (l trimBoth beginsWith: '"') ifFalse: [uses add: method -> l trimBoth]]].
writers := uses reject: [:u | (u value includesSubstring: 'FieldIndexes at: aBaseClass ifAbsent:')
  or: [(u value includesSubstring: 'FieldIndexes isNil') and: [(u value includesSubstring: ':=') not]]].
c that: 'only _initializeFieldIndexes writes the table'
  is: (writers collect: [:u | u key]) asSet asArray equals: #('PBCodec class >> _initializeFieldIndexes').
c that: 'it assigns it once, guarded by isNil'
  is: { (writers select: [:u | u value includesSubstring: 'FieldIndexes :=']) size.
    (uses anySatisfy: [:u | u key = 'PBCodec class >> _initializeFieldIndexes'
      and: [u value includesSubstring: 'FieldIndexes isNil ifFalse: [^ self]']]) } equals: #(1 true).
c that: 'no method answers it' is: (uses anySatisfy: [:u | u value includesSubstring: '^ FieldIndexes']) equals: false.
c report
