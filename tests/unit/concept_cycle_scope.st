"EXPECT: ok 13"
"The cycle stack of the defined concepts (values phases 1-3, Task 12, M7, decision V-10): a ScopedValue bound to an
 immutable Array of the keys { record. name } being evaluated, as rc6's _EVALUATING (semantic/entities.py:893-912) is
 a ContextVar holding a frozenset, shared by the readers of a thread. A record is told by identity.

 The reader-level cases drive PBEntityConceptReader >> concept:of:during: with blocks. Two of them leave an
 evaluation otherwise than by its block's answer or a signal: a method that answers by a non-local return from
 inside the block, after which the same concept evaluates again; and an actor that evaluates the concept while the
 caller's thread is inside the same key, which is not refused, since the scope is the thread's (the binding is not
 seen by the actor's thread; the caller still sees its key after the actor answered). The actor's block runs on its
 worker and the caller waits for the Future outside every actor. The last checks read defined concepts through a
 session, direct and indirect cycles, with rc6's text."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

Object subclass: #CycleProbe.

"Answers by a non-local return from inside the evaluation of the concept aName of aRecord."
CycleProbe >> early: aReader concept: aName of: aRecord
  aReader concept: aName of: aRecord during: [^ 'returned'].
  ^ 'not reached'.

"aBlock's value, on the receiver's thread when the receiver is an actor."
CycleProbe >> run: aBlock
  ^ aBlock value.

| c reader other composed a b twin refused text scratch space db order outcome |
c := Check new.
reader := PBEntityConceptReader basicNew _setEntityReader: nil schema: nil.
other := PBEntityConceptReader basicNew _setEntityReader: nil schema: nil.
composed := PBCompositionReader basicNew _setEntityReader: nil schema: nil.
a := PBEntityRecord typeName: 'acme.T' state: (PBFrozenDict withAssociations: { 'n' -> 1 }) parents: nil.
b := PBEntityRecord typeName: 'acme.U' state: (PBFrozenDict withAssociations: { 'n' -> 1 }) parents: nil.
twin := PBEntityRecord typeName: 'acme.T' state: (PBFrozenDict withAssociations: { 'n' -> 1 }) parents: nil.
"The class and text of what aBlock signals, or its answer."
refused := [:aBlock | [aBlock value] on: Error do: [:e | e return: { e class name. e messageText }]].
text := [:aName :aType | { #PBValidationError.
  'The defined concept ''' , aName , ''' of ''' , aType , ''' reads itself' }].

c that: 'a concept that reads itself is refused, naming the concept and the type'
  is: (refused value: [reader concept: 'x' of: a during: [reader concept: 'x' of: a during: [1]]])
  equals: (text value: 'x' value: 'acme.T').
c that: 'an indirect cycle (x, y of another record, x) is refused when x is asked again, not before'
  is: (refused value: [| reached |
    reached := OrderedCollection new.
    { refused value: [reader concept: 'x' of: a during: [reached add: 1.
        reader concept: 'y' of: b during: [reached add: 2.
          reader concept: 'x' of: a during: [reached add: 3]]]]. reached asArray }])
  equals: { text value: 'x' value: 'acme.T'. #(1 2) }.
c that: 'a diamond is no cycle: two concepts read the same third one, one after the other'
  is: (refused value: [reader concept: 'top' of: a during: [
      (reader concept: 'left' of: a during: [reader concept: 'base' of: a during: [1]])
        + (reader concept: 'right' of: a during: [reader concept: 'base' of: a during: [2]])
        + (reader concept: 'base' of: a during: [4])]])
  equals: 7.
c that: 'the same name on another record with the same content is no cycle (a record is told by identity)'
  is: (refused value: [reader concept: 'x' of: a during: [reader concept: 'x' of: twin during: [8]]])
  equals: 8.
c that: 'an evaluation that signals ends its scope: the same concepts evaluate again after it'
  is: (refused value: [| seen |
    seen := OrderedCollection new.
    seen add: ([reader concept: 'x' of: a during: [reader concept: 'y' of: a during: [PBUserError signal: 'boom']]]
      on: PBUserError do: [:e | e return: e messageText]).
    seen add: (reader concept: 'x' of: a during: [reader concept: 'y' of: a during: [2]]).
    seen asArray])
  equals: #('boom' 2).
c that: 'a handler installed outside the evaluation sees no key, before the unwinding too (rc6''s except runs after the reset)'
  is: (refused value: [
    [reader concept: 'x' of: a during: [PBUserError signal: 'boom']]
      on: PBUserError do: [:e | e return: (reader concept: 'x' of: a during: [e messageText])]])
  equals: 'boom'.
c that: 'a signal handled inside an evaluation ends the inner scope only: the inner concept evaluates again, the outer one is still refused'
  is: (refused value: [reader concept: 'x' of: a during: [ | first |
      first := [reader concept: 'y' of: a during: [PBUserError signal: 'boom']]
        on: PBUserError do: [:e | e return: 'caught'].
      { first. reader concept: 'y' of: a during: [3].
        refused value: [reader concept: 'x' of: a during: [4]] }]])
  equals: { 'caught'. 3. text value: 'x' value: 'acme.T' }.
c that: 'the readers of a thread share the scope (rc6''s ContextVar): a cycle through a second reader is refused'
  is: (refused value: [reader concept: 'x' of: a during: [other concept: 'x' of: a during: [1]]])
  equals: (text value: 'x' value: 'acme.T').
c that: 'the reader of the install audit shares it too'
  is: (refused value: [composed concept: 'x' of: a during: [reader concept: 'y' of: a during: [
      composed concept: 'x' of: a during: [1]]]])
  equals: (text value: 'x' value: 'acme.T').
c that: 'a non-local return out of an evaluation ends its scope: the same concept evaluates again after it'
  is: { CycleProbe new early: reader concept: 'x' of: a. refused value: [reader concept: 'x' of: a during: [5]] }
  equals: #('returned' 5).
c that: 'an actor evaluates a concept the caller''s thread is evaluating: not refused (the scope is the thread''s), and the caller still sees its key'
  is: (refused value: [reader concept: 'x' of: a during: [| inActor |
    inActor := (CycleProbe new asActor run: [refused value: [reader concept: 'x' of: a during: [6]]])
      waitWithin: 60000.
    { inActor. refused value: [reader concept: 'x' of: a during: [7]] }]])
  equals: { 6. text value: 'x' value: 'acme.T' }.

"Through a session: a defined concept that reads itself, and two that read each other (made by replacing)."
scratch := (Smalltalk getenv: 'WORK') isNil
  ifTrue: ['../interop/out'] ifFalse: [(Smalltalk getenv: 'WORK') , '/scratch'].
scratch := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/concept-cycle.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: scratch , '/space').
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].
 order := db run: [:t | | s company customer |
   s := t semanticSession.
   company := s create: 'acme.core.Company' with: { 'name' -> 'Co' }.
   customer := s create: 'acme.sales.Customer' with: { 'name' -> 'C'. 'company' -> company. 'credit_limit' -> (Decimal fromString: '1.00') }.
   (s create: 'acme.sales.Order' with: { 'number' -> 1. 'company' -> company. 'customer' -> customer }) entity]
   attributedTo: (PBAttribution agent: 'ann').
 outcome := [:aName | refused value: [| tr held |
   tr := db newTransaction.
   [| session entities |
     session := tr semanticSession.
     entities := PBEntityReader on: session.
     held := entities attribute: aName of: (entities versionAt: order name)] ensure: [tr abort].
   held]].
 db run: [:t | | s p |
   s := t semanticSession.
   p := s propose: 'defined_concept' about: 'acme.sales.Order.big' value: #('attr' 'big').
   s accept: p] attributedTo: (PBAttribution agent: 'bea').
 c that: 'read through a session, a concept that reads itself is refused with rc6''s text, at every read'
   is: { outcome value: 'big'. outcome value: 'big' }
   equals: { text value: 'big' value: 'acme.sales.Order'. text value: 'big' value: 'acme.sales.Order' }.
 "a reads number, b reads a, then a is replaced to read b: the cycle goes through both."
 db run: [:t | | s p q |
   s := t semanticSession.
   p := s propose: 'defined_concept' about: 'acme.sales.Order.low' value: #('>' #('attr' 'number') #('const' 0)).
   p := s accept: p.
   q := s propose: 'defined_concept' about: 'acme.sales.Order.high' value: #('attr' 'low').
   s accept: q.
   s replace: p with: #('attr' 'high') reason: 'a cycle'] attributedTo: (PBAttribution agent: 'bea').
 c that: 'two concepts that read each other are refused, naming the one asked first'
   is: { outcome value: 'low'. outcome value: 'high' }
   equals: { text value: 'low' value: 'acme.sales.Order'. text value: 'high' value: 'acme.sales.Order' }]
  ensure: [space close].
c report displayNl.
