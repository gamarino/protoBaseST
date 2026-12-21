"-- _acmefixtures.st: rc6's registry fixture modules for the entity read tests (plan phase 3, Task 12a) --

proto_db v2.0.0rc6 tests/unit/semantic_modules, in the Smalltalk module spelling (S1) and its declaration spelling
(S1-D; decisions P2-1, P2-11), each class commented with the Python class it ports. entity_read_fields.st reads them;
never run as a test on its own (the runner skips files starting with '_').

The modules the spaces rc6's tests build list (tests/interop/py_rc6_entity_reads.py): their composition must equal
the catalog items rc6 stored, which the semantic session verifies before it reads (a difference is refused there):

  AcmeUnknownFixture   acme_unknown (acme_unknown.py; depends on acme_sales): three fields of acme.sales.Customer
                       that admit UNKNOWN and NO_VALUE (D83)
  AcmeQtyFixture       acme_qty (acme_qty.py; no dependencies): acme.inv.Item (the computed shout is defined in
                       Python: S3-P), acme.inv.Bin, acme.kind.Base and acme.kind.Sub
  AcmeMigrateFixture   acme_migrate (acme_migrate.py; depends on acme_sales and acme_qty): owner_name of
                       acme.inv.Item, liked of acme.sales.Customer, and the relationship acme.sales.Liking

The modules rc6's test_semantic_classes.py reads in memory:

  AcmeReadsFixture     acme_reads (acme_reads.py): acme.reads.Thing, whose computed attributes read an rc4 data
                       default and each other, and acme.reads.Holder
  AcmeRushFixture      acme_rush (acme_rush.py; depends on acme_sales): acme.sales.RushOrder, a subtype of Order
  AcmeExpressFixture   acme_express (acme_express.py; depends on acme_sales): acme.sales.ExpressOrder, a subtype of
                       Order that redefines number's presentation and the intent confirm
  AcmeZlateFixture     acme_zlate (acme_zlate.py; depends on acme_sales): number of acme.sales.Order relabelled
  AcmeDiamondFixture   acme_diamond (acme_diamond.py): D(B, C), B(A), C(A)

The module a space entity_read_roles.st reads lists (plan Task 12b):

  AcmeLateCountFixture acme_late_count (acme_late_count.py; depends on acme_sales): the maintained aggregates
                       line_count of acme.sales.Order and open_orders of acme.sales.Customer, added to types whose
                       entities may already exist"

Import from: 'protobase'.

"=== acme_unknown (acme_unknown.py) =============================================================="

PBModule subclass: #AcmeUnknownFixture.
AcmeUnknownFixture class >> moduleName ^ 'acme_unknown'.
AcmeUnknownFixture class >> depends ^ #('acme_sales').
AcmeUnknownFixture class >> extensions ^ { AcmeUnknownCustomer }.

"acme_unknown.py class CustomerUnknown(Extension)."
PBExtension subclass: #AcmeUnknownCustomer.
AcmeUnknownCustomer class >> extends ^ 'acme.sales.Customer'.
AcmeUnknownCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'tax_id' type: 'str'
        with: { 'unknown_allowed' -> true. 'meaning' -> 'The tax identifier, when the customer has one' }.
      PBFieldDescriptor named: 'score' type: 'int'
        with: { 'unknown_allowed' -> true. 'meaning' -> 'The credit score, from 0 to 10' }.
      PBFieldDescriptor named: 'rating' type: 'int'
        with: { 'unknown_allowed' -> true. 'sensitivity' -> 'secret'. 'meaning' -> 'The internal risk rating' } }.

"=== acme_qty (acme_qty.py) ======================================================================"

PBModule subclass: #AcmeQtyFixture.
AcmeQtyFixture class >> moduleName ^ 'acme_qty'.
AcmeQtyFixture class >> extensions ^ { AcmeQtyItem. AcmeQtyBin. AcmeQtyBase. AcmeQtySub }.

"acme_qty.py class Item(DBObject)."
PBExtension subclass: #AcmeQtyItem.
AcmeQtyItem class >> typeName ^ 'acme.inv.Item'.
AcmeQtyItem class >> entity ^ { 'meaning' -> 'Something kept in stock' }.
AcmeQtyItem class >> descriptors
  ^ { PBFieldDescriptor named: 'qty' type: 'int' with: { 'meaning' -> 'How many are in stock' }.
      PBFieldDescriptor named: 'label' type: 'str' with: { 'meaning' -> 'What the item is called on its shelf' }.
      PBFieldDescriptor named: 'code' type: 'str'
        with: { 'sensitivity' -> 'secret'. 'meaning' -> 'The supplier''s internal code' }.
      PBFieldDescriptor named: 'weight' type: 'int' with: { 'meaning' -> 'The weight of one item, in grams' }.
      PBComputedDescriptor named: 'heavy' expression: 'weight > 1000'
        with: { 'meaning' -> 'Whether one item weighs more than a kilogram' }.
      PBComputedDescriptor named: 'shout' languages: #('python') with: { 'meaning' -> 'The label in capitals' } }.

"acme_qty.py class Bin(DBObject)."
PBExtension subclass: #AcmeQtyBin.
AcmeQtyBin class >> typeName ^ 'acme.inv.Bin'.
AcmeQtyBin class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'items' target: 'acme.inv.Item' with: { 'cardinality' -> 'many-to-many' } }.

"acme_qty.py class Base(DBObject)."
PBExtension subclass: #AcmeQtyBase.
AcmeQtyBase class >> typeName ^ 'acme.kind.Base'.
AcmeQtyBase class >> descriptors ^ { PBFieldDescriptor named: 'size' type: 'int' }.

"acme_qty.py class Sub(Base)."
PBExtension subclass: #AcmeQtySub.
AcmeQtySub class >> typeName ^ 'acme.kind.Sub'.
AcmeQtySub class >> supertypes ^ #('acme.kind.Base').
AcmeQtySub class >> descriptors ^ { PBFieldDescriptor named: 'note' type: 'str' }.

"=== acme_migrate (acme_migrate.py) =============================================================="

PBModule subclass: #AcmeMigrateFixture.
AcmeMigrateFixture class >> moduleName ^ 'acme_migrate'.
AcmeMigrateFixture class >> depends ^ #('acme_sales' 'acme_qty').
AcmeMigrateFixture class >> extensions ^ { AcmeMigrateItemOwner. AcmeMigrateCustomerLikes. AcmeMigrateLiking }.

"acme_migrate.py class ItemOwner(Extension)."
PBExtension subclass: #AcmeMigrateItemOwner.
AcmeMigrateItemOwner class >> extends ^ 'acme.inv.Item'.
AcmeMigrateItemOwner class >> descriptors
  ^ { PBFieldDescriptor named: 'owner_name' type: 'str'
        with: { 'meaning' -> 'The cell name of the customer who owns the item' } }.

"acme_migrate.py class CustomerLikes(Extension)."
PBExtension subclass: #AcmeMigrateCustomerLikes.
AcmeMigrateCustomerLikes class >> extends ^ 'acme.sales.Customer'.
AcmeMigrateCustomerLikes class >> descriptors
  ^ { PBRelationDescriptor named: 'liked' target: 'acme.catalog.Product'
        with: { 'cardinality' -> 'many'. 'meaning' -> 'The products the customer likes' } }.

"acme_migrate.py class Liking(Relationship)."
PBRelationship subclass: #AcmeMigrateLiking.
AcmeMigrateLiking class >> typeName ^ 'acme.sales.Liking'.
AcmeMigrateLiking class >> entity ^ { 'meaning' -> 'A customer likes a product, since a date' }.
AcmeMigrateLiking class >> descriptors
  ^ { PBRoleDescriptor named: 'customer' target: 'acme.sales.Customer'.
      PBRoleDescriptor named: 'target' target: 'acme.catalog.Product'.
      PBFieldDescriptor named: 'since' type: 'str' with: { 'meaning' -> 'Since when, an ISO date' } }.

"=== acme_reads (acme_reads.py) =================================================================="

PBModule subclass: #AcmeReadsFixture.
AcmeReadsFixture class >> moduleName ^ 'acme_reads'.
AcmeReadsFixture class >> extensions ^ { AcmeReadsThingData. AcmeReadsThing. AcmeReadsHolder }.

"acme_reads.py @reads.extends('acme.reads.Thing') class ThingData: an rc4 data default in the type's chain."
PBExtension subclass: #AcmeReadsThingData.
AcmeReadsThingData class >> extends ^ 'acme.reads.Thing'.
AcmeReadsThingData class >> rate ^ 3.

"acme_reads.py class Thing(DBObject)."
PBExtension subclass: #AcmeReadsThing.
AcmeReadsThing class >> typeName ^ 'acme.reads.Thing'.
AcmeReadsThing class >> descriptors
  ^ { PBFieldDescriptor named: 'a' type: 'int'.
      PBFieldDescriptor named: 'b' type: 'int' with: { 'default' -> 10 }.
      PBComputedDescriptor named: 'plus_rate' expression: 'a + rate'.
      PBComputedDescriptor named: 'plus_b' expression: 'a + b'.
      PBComputedDescriptor named: 'twice' expression: 'a * 2'.
      PBComputedDescriptor named: 'chained' expression: 'twice + 1'.
      PBComputedDescriptor named: 'direct' expression: 'a * 2 + 1'.
      PBRelationDescriptor named: 'holder' target: 'acme.reads.Holder'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'things' } }.

"acme_reads.py class Holder(DBObject)."
PBExtension subclass: #AcmeReadsHolder.
AcmeReadsHolder class >> typeName ^ 'acme.reads.Holder'.
AcmeReadsHolder class >> descriptors
  ^ { PBRelationDescriptor named: 'things' target: 'acme.reads.Thing'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'holder' }.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'things'. 'sum' -> 'twice' }.
      PBAggregateDescriptor named: 'count' with: { 'over' -> 'things'. 'count' -> true } }.

"=== acme_rush, acme_express, acme_zlate (acme_rush.py, acme_express.py, acme_zlate.py) =========="

PBModule subclass: #AcmeRushFixture.
AcmeRushFixture class >> moduleName ^ 'acme_rush'.
AcmeRushFixture class >> depends ^ #('acme_sales').
AcmeRushFixture class >> extensions ^ { AcmeRushOrder }.

"acme_rush.py class RushOrder(Order)."
PBExtension subclass: #AcmeRushOrder.
AcmeRushOrder class >> typeName ^ 'acme.sales.RushOrder'.
AcmeRushOrder class >> supertypes ^ #('acme.sales.Order').
AcmeRushOrder class >> entity
  ^ { 'meaning' -> 'An order delivered before the others'. 'label' -> 'Rush order' }.
AcmeRushOrder class >> descriptors ^ { PBFieldDescriptor named: 'priority' type: 'int' }.

PBModule subclass: #AcmeExpressFixture.
AcmeExpressFixture class >> moduleName ^ 'acme_express'.
AcmeExpressFixture class >> depends ^ #('acme_sales').
AcmeExpressFixture class >> extensions ^ { AcmeExpressOrder }.

"acme_express.py class ExpressOrder(Order)."
PBExtension subclass: #AcmeExpressOrder.
AcmeExpressOrder class >> typeName ^ 'acme.sales.ExpressOrder'.
AcmeExpressOrder class >> supertypes ^ #('acme.sales.Order').
AcmeExpressOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'label' -> 'Express no.' }.
      PBIntent named: 'confirm'
        with: { 'meaning' -> 'Confirm the express order: confirmed, and flagged as expedited' }
        do: [:this | (this inherited confirm) with: 'expedited' value: true] }.

PBModule subclass: #AcmeZlateFixture.
AcmeZlateFixture class >> moduleName ^ 'acme_zlate'.
AcmeZlateFixture class >> depends ^ #('acme_sales').
AcmeZlateFixture class >> extensions ^ { AcmeZlateNumber }.

"acme_zlate.py class LateNumber(Extension)."
PBExtension subclass: #AcmeZlateNumber.
AcmeZlateNumber class >> extends ^ 'acme.sales.Order'.
AcmeZlateNumber class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'label' -> 'Late no.' } }.

"=== acme_diamond (acme_diamond.py) =============================================================="

PBModule subclass: #AcmeDiamondFixture.
AcmeDiamondFixture class >> moduleName ^ 'acme_diamond'.
AcmeDiamondFixture class >> extensions ^ { AcmeDiamondA. AcmeDiamondB. AcmeDiamondC. AcmeDiamondD }.

PBExtension subclass: #AcmeDiamondA.
AcmeDiamondA class >> typeName ^ 'acme.diamond.A'.
AcmeDiamondA class >> entity ^ { 'key' -> #('x') }.
AcmeDiamondA class >> descriptors ^ { PBFieldDescriptor named: 'x' type: 'int' with: { 'label' -> 'x of A' } }.

PBExtension subclass: #AcmeDiamondB.
AcmeDiamondB class >> typeName ^ 'acme.diamond.B'.
AcmeDiamondB class >> supertypes ^ #('acme.diamond.A').
AcmeDiamondB class >> descriptors ^ { PBFieldDescriptor named: 'x' type: 'int' with: { 'label' -> 'x of B' } }.

PBExtension subclass: #AcmeDiamondC.
AcmeDiamondC class >> typeName ^ 'acme.diamond.C'.
AcmeDiamondC class >> supertypes ^ #('acme.diamond.A').
AcmeDiamondC class >> descriptors
  ^ { PBFieldDescriptor named: 'x' type: 'int' with: { 'label' -> 'x of C' }.
      PBFieldDescriptor named: 'y' type: 'str' }.

PBExtension subclass: #AcmeDiamondD.
AcmeDiamondD class >> typeName ^ 'acme.diamond.D'.
AcmeDiamondD class >> supertypes ^ #('acme.diamond.B' 'acme.diamond.C').
AcmeDiamondD class >> descriptors ^ { PBFieldDescriptor named: 'z' type: 'bool' }.

"=== acme_late_count (acme_late_count.py, plan Task 12b) ========================================="

PBModule subclass: #AcmeLateCountFixture.
AcmeLateCountFixture class >> moduleName ^ 'acme_late_count'.
AcmeLateCountFixture class >> depends ^ #('acme_sales').
AcmeLateCountFixture class >> extensions ^ { AcmeLateCountOrder. AcmeLateCountCustomer }.

"acme_late_count.py class OrderLineCount(Extension)."
PBExtension subclass: #AcmeLateCountOrder.
AcmeLateCountOrder class >> extends ^ 'acme.sales.Order'.
AcmeLateCountOrder class >> descriptors
  ^ { PBAggregateDescriptor named: 'line_count' with: { 'over' -> 'lines'. 'count' -> true. 'maintained' -> true } }.

"acme_late_count.py class CustomerOpenOrders(Extension)."
PBExtension subclass: #AcmeLateCountCustomer.
AcmeLateCountCustomer class >> extends ^ 'acme.sales.Customer'.
AcmeLateCountCustomer class >> descriptors
  ^ { PBAggregateDescriptor named: 'open_orders'
        with: { 'over' -> 'orders'. 'where' -> 'state != ''cancelled'''. 'count' -> true. 'maintained' -> true } }.
