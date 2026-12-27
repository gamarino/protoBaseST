"EXPECT: m07_1 ok (6 checks)"
"PENDING: phase 5 Task 9. Remove these two lines when the writes this program sends exist."
'SKIP: pending phase 5 Task 9' displayNl.
Smalltalk exit: 0.
Import from: 'protobase'.
Import from: '../tutorial/_lesson'.

"A model chapter example, draft.
 Chapter: docs/tutorial/model/07-declaring-a-model-in-smalltalk.md

 What it shows: declaring one kind, installing it and reading the catalog.

 It creates its own database in a new temporary directory and writes it from Smalltalk. It is written
 against the planned write spelling S5-W and is pending: the expected values have not been run.
 Run it: STPATH=<repository>/src protost 07_declaring_a_model_1_simple.st"

| lesson dir space db view customer |
lesson := Lesson named: 'm07_1'.
dir := FileSystem temp / ('pbst-model-m07_1-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString).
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

"Install it: a commit like any other. From now on the database knows what a customer is."
db run: [:tr | tr installModule: 'shop_model'].
lesson check: 'the modules the database lists' is: db newTransaction installedModules asArray equals: #('base' 'shop_model').

"The catalog, read back from the database, not from the classes above."
view := db newTransaction model.
customer := view describe: 'shop.Customer'.
lesson check: 'the meaning is stored' is: customer meaning equals: 'Somebody who has bought from the shop at least once'.
lesson check: 'and the other word for it' is: (customer at: 'synonyms') asArray equals: #('client').
lesson check: 'a name is required' isTrue: ((customer attributeNamed: 'name') at: 'required').
lesson check: 'and is personal data' is: ((customer attributeNamed: 'name') at: 'sensitivity') equals: 'personal'.
lesson check: 'since is a date' is: ((customer attributeNamed: 'since') at: 'value_type') equals: 'date'.

space close.
lesson finish.
