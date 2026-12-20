"EXPECT: ok 6"
"PBInvariant's redeclaration (plan phase 2, Task 9d, carry 2). exprtext.st declares PBInvariant for its class-side
 nameOf: (the R279 name of an unnamed invariant); declarations.st declares it again with its instance variables.
 protoST keeps a class's methods when a declaration only adds instance variables, and drops its class-side methods
 when a declaration changes its superclass: this program shows both, then loads declarations.st over a PBInvariant
 whose superclass was changed, and nameOf: answers invariant_9d9f212a again, as declarations.st defines it after its
 declaration. The tree is the one of tests/unit/expression_text.st and test_semantic_descriptors.py."
Import from: 'protobase/exprtext'.
Import from: '_check'.

| c tree nameOf |
c := Check new.
tree := #('<=' #('attr' 'committed') #('attr' 'credit_limit')).
nameOf := [[PBInvariant nameOf: tree] on: MessageNotUnderstood do: [:e | e return: 'not understood']].

c that: 'nameOf: after exprtext.st' is: nameOf value equals: 'invariant_9d9f212a'.

Object subclass: #PBInvariant instanceVariableNames: 'name tree spec'.
c that: 'nameOf: after a redeclaration that adds instance variables' is: nameOf value equals: 'invariant_9d9f212a'.

Error subclass: #PBInvariant.
c that: 'a redeclaration under another superclass drops nameOf:' is: nameOf value equals: 'not understood'.
c that: 'the name itself is PBExpressionText invariantNameOf:'
  is: (PBExpressionText invariantNameOf: tree) equals: 'invariant_9d9f212a'.

Import from: 'protobase/declarations'.
c that: 'nameOf: after declarations.st redeclares PBInvariant' is: nameOf value equals: 'invariant_9d9f212a'.
c that: 'PBInvariant''s superclass after declarations.st' is: PBInvariant superclass equals: Object.

c report displayNl.
