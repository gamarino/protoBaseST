"EXPECT: ok 7"
"The Module items of the semantic kit's two modules (plan phase 2, Task 12): proto_db v2.0.0rc6
 tests/unit/test_semantic_compose.py::test_module_contributions_of_the_demo (:41-55), ported over
 src/protobase/modules/acme_sales.st and acme_delivery.st. The registry is PBRegistry build: of base, acme_sales and
 acme_delivery from the image's directory (Python's build('acme_delivery') of :30-31); PBCatalogItems moduleItem:in:
 is Python's module_contributions. The two modules' whole records are compared with proto_db's by
 tests/interop/rc6_module_records.sh; this test states the test's own assertions."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

| c registry sales delivery dictOf textOf |
c := Check new.
dictOf := [:assocs | | d | d := Dictionary new. assocs do: [:each | d at: each key put: each value]. d].
"'<error class>: <text>' of what aBlock signals, or 'no error'."
textOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].

registry := PBRegistry build: #('base' 'acme_sales' 'acme_delivery') from: PBModuleDirectory image.
sales := PBCatalogItems moduleItem: 'acme_sales' in: registry.
c that: 'acme_sales is named, at version 1, without depends'
  is: { sales at: 'name'. sales at: 'version'. sales includesKey: 'depends' }
  equals: #('acme_sales' '1' false).
c that: 'acme_sales extends its five types in declaration order'
  is: ((sales at: 'extensions') collect: [:each | each at: 'extends']) asArray
  equals: #('acme.core.Company' 'acme.sales.Customer' 'acme.catalog.Product' 'acme.sales.OrderLine' 'acme.sales.Order').
delivery := PBCatalogItems moduleItem: 'acme_delivery' in: registry.
c that: 'the acme_delivery module item'
  is: delivery
  equals: (dictOf value: {
    'name' -> 'acme_delivery'. 'version' -> '1'. 'depends' -> #('acme_sales').
    'extensions' -> { dictOf value: {
      'module' -> 'acme_delivery'. 'extends' -> 'acme.sales.Order'.
      'elements' -> {
        dictOf value: { 'name' -> 'delivery_date'. 'kind' -> 'field'. 'value_type' -> 'date'.
          'meaning' -> 'The committed delivery date' }.
        dictOf value: { 'name' -> 'number'. 'kind' -> 'field'. 'value_type' -> 'int'. 'required' -> true.
          'label' -> (dictOf value: { 'und' -> 'Order no.' }) } } } } }).
c that: 'the base module item'
  is: (PBCatalogItems moduleItem: 'base' in: registry)
  equals: (dictOf value: { 'name' -> 'base'. 'version' -> '1' }).
"proto_db's text, recorded from rc6's module_contributions over the same three modules."
c that: 'a module the registry does not contain is refused'
  is: (textOf value: [PBCatalogItems moduleItem: 'acme_rush' in: registry])
  equals: 'PBValidationError: Semantic composition: the registry [''base'', ''acme_sales'', ''acme_delivery''] does not contain the module ''acme_rush'''.

"The relationship type and the intents of acme_sales (test_an_extension_of_a_relationship_states_its_kind, :67-70,
 over the kit's module; the intents' kind in the registry)."
c that: 'the extension of acme.sales.OrderLine states kind relationship'
  is: ((((sales at: 'extensions') at: 4) at: 'entity') at: 'kind')
  equals: 'relationship'.
c that: 'add_line and confirm are intents of acme.sales.Order'
  is: ((((registry chainOf: 'acme.sales.Order') detect: [:each | each module = 'acme_sales']) definitions
    select: [:each | each value isIntent]) collect: [:each | each key]) asArray
  equals: #('add_line' 'confirm').
c report displayNl.
