"EXPECT: m07_x ok (3 checks)"
"PENDING: phase 5 Task 9. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 9' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/07-declaring-a-model-in-smalltalk.md

 What it shows: the exercises of the chapter, checked.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 07_declaring_a_model_exercises.st"

| lesson dir space db view customer |
lesson := Lesson named: 'm07_x'.
dir := FileSystem temp / ('pbst-model-m07_x-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"A module of one kind, written in Smalltalk: what a customer is, and which facts it carries."
PBModule subclass: #ShopModelModule.
ShopModelModule class >> moduleName  ^ 'shop_model'.
ShopModelModule class >> depends     ^ #().
ShopModelModule class >> extensions  ^ { ShopCustomer }.
PBExtension subclass: #ShopCustomer.
ShopCustomer class >> typeName ^ 'shop.Customer'.
ShopCustomer class >> entity
  ^ { 'meaning' -> 'Somebody who has bought from the shop at least once'. 'label' -> 'Customer'. 'synonyms' -> #('client') }.
ShopCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name'. 'sensitivity' -> 'personal' }.
      PBFieldDescriptor named: 'since' type: 'date' with: { 'meaning' -> 'The day of the first purchase' } }.

"Exercise 1: which facts of a customer are personal?"
db run: [:tr | tr installModule: 'shop_model'].
view := db newTransaction model.
customer := view describe: 'shop.Customer'.
lesson check: 'exercise 1' is: ((customer attributes select: [:each | (each at: 'sensitivity') = 'personal']) collect: [:each | each at: 'name']) asArray equals: #('name').

"Exercise 2: a customer with no name, and one with a name."
lesson check: 'exercise 2, refused' signals: PBValidationError containing: 'name' during: [
    db run: [:tr | tr semanticSession create: 'shop.Customer' with: #()]].
db run: [:tr | tr semanticSession create: 'shop.Customer' with: { 'name' -> 'Joan Roca' }].
lesson check: 'exercise 2, accepted' is: (db newTransaction model extentOf: 'shop.Customer') members size equals: 1.

space close.
lesson finish.
