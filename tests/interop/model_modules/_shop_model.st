"_shop_model.st: the module shop_model of model chapter M7, as examples/model/07_declaring_a_model_1_simple.st and
 07_declaring_a_model_exercises.st declare it inside the program (lines 21 to 31 of each, copied verbatim; the test
 model_program_spaces.sh fails when a copy differs from its program). Imported by _st_rc6_semantic_replay.st through
 st_semantic_to_py.sh $ST_EXTRA_MODULES, so that the spaces those programs write are answered from Smalltalk (phase 5
 fix wave, final review F6). Never run as a test on its own."
Import from: 'protobase'.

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
