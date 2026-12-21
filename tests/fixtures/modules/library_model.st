"-- tests/fixtures/modules/library_model.st: the registry module library_model, a test fixture --

proto_db v2.0.0rc6 examples/tutorial/semantic/01a_your_first_model.py, the module text LIBRARY_MODEL the chapter
script declares inside the script (:53-97, chapter docs/tutorial/semantic-model/01a-your-first-model.md, line 41), in
the Smalltalk module spelling (S1) and its declaration spelling (S1-D; decisions P2-1, P2-11).

A test fixture, not shipped (gate answer Q4, decision P3-30): no file of src/ imports it. Only the replay harnesses
load it (tests/interop/rc6_semantic_replay.sh puts tests/fixtures/modules on STPATH), so that the rc6 corpus's
databases that list library_model are replayed. The loading rule (src/protobase/semstore.st, step 7) checks its
Module item against the one proto_db stored when the chapter installed the module.

  LibraryModelModule   the module library_model (:58), no dependencies
  LibraryModelMember   library.Member (:61-71)
  LibraryModelBook     library.Book (:74-81)
  LibraryModelLoan     library.Loan, with one invariant (:84-96)"

Import from: 'protobase'.

PBModule subclass: #LibraryModelModule.
LibraryModelModule class >> moduleName  ^ 'library_model'.
LibraryModelModule class >> depends     ^ #().
LibraryModelModule class >> extensions  ^ { LibraryModelMember. LibraryModelBook. LibraryModelLoan }.

"01a_your_first_model.py:61-71 (class Member(DBObject))."
PBExtension subclass: #LibraryModelMember.
LibraryModelMember class >> typeName ^ 'library.Member'.
LibraryModelMember class >> entity
  ^ { 'meaning' -> 'A person registered to borrow books'. 'label' -> 'Member'.
      'synonyms' -> #('reader' 'patron'). 'key' -> #('card') }.
LibraryModelMember class >> descriptors
  ^ { PBFieldDescriptor named: 'card' type: 'int' with: { 'required' -> true. 'label' -> 'Card number' }.
      PBFieldDescriptor named: 'name' type: 'str'
        with: { 'required' -> true. 'label' -> 'Name'. 'sensitivity' -> 'personal' }.
      PBRelationDescriptor named: 'loans' target: 'library.Loan'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'member' }.
      PBAggregateDescriptor named: 'on_loan'
        with: { 'over' -> 'loans'. 'count' -> true. 'where' -> 'state == ''out'''. 'maintained' -> true.
                'meaning' -> 'How many books the member has borrowed and not returned' } }.

"01a_your_first_model.py:74-81 (class Book(DBObject))."
PBExtension subclass: #LibraryModelBook.
LibraryModelBook class >> typeName ^ 'library.Book'.
LibraryModelBook class >> entity
  ^ { 'meaning' -> 'One physical copy of a title on the library''s shelves'. 'label' -> 'Book'.
      'key' -> #('barcode') }.
LibraryModelBook class >> descriptors
  ^ { PBFieldDescriptor named: 'barcode' type: 'str' with: { 'required' -> true. 'label' -> 'Barcode' }.
      PBFieldDescriptor named: 'title' type: 'str' with: { 'required' -> true. 'label' -> 'Title' }.
      PBRelationDescriptor named: 'loans' target: 'library.Loan'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'book' } }.

"01a_your_first_model.py:84-96 (class Loan(DBObject)): the descriptors in the class body's order, then the
 invariant of __constraints__ (:93-96)."
PBExtension subclass: #LibraryModelLoan.
LibraryModelLoan class >> typeName ^ 'library.Loan'.
LibraryModelLoan class >> entity
  ^ { 'meaning' -> 'A book lent to a member for a number of days'. 'label' -> 'Loan' }.
LibraryModelLoan class >> descriptors
  ^ { PBRelationDescriptor named: 'member' target: 'library.Member'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'loans' }.
      PBRelationDescriptor named: 'book' target: 'library.Book'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'loans' }.
      PBFieldDescriptor named: 'days' type: 'int'
        with: { 'required' -> true. 'unit' -> 'day'. 'meaning' -> 'How long the member may keep the book' }.
      PBFieldDescriptor named: 'state' type: (PBEnum values: #('out' 'returned'))
        with: { 'default' -> 'out'. 'meaning' -> 'Whether the book is still with the member' }.
      PBInvariant expression: 'days >= 1 and days <= 28'
        with: { 'name' -> 'loan_length'. 'meaning' -> 'A loan lasts from 1 to 28 days'.
                'message' -> 'A loan of {days} days is not between 1 and 28' } }.
