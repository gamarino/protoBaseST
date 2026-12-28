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
  AcmeFloatFieldFixture, AcmeHalfSurfaceFixture
                       acme_float_field and acme_half_surface (acme_ill_kinded.py; plan Task 22): the float field
                       surface of acme.sales.Customer, and the computed half that divides it (read once a
                       change_type migration made surface a decimal)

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
                       entities may already exist

The modules the spaces of the lineage set list (plan Task 13):

  AcmeLnFixture        acme_ln (acme_lineage.py): identified relationships with periods of dates (acme.ln.Price)
                       and of datetimes (acme.ln.Rate), an entity with a period (acme.ln.Contract), and roles bound
                       by lineage (Customer.contract, Quote.standing, Subscription.rate)
  AcmeIdnFixture       acme_idn (acme_identified.py): the identified relationship acme.idn.Line, the relationship
                       acme.idn.Shipment that targets it, and acme.idn.Watch

The modules the spaces of the query set list (plan Task 14a):

  AcmeVtFixture        acme_vt (acme_valid_time.py): periods of dates on an entity (acme.vt.Contract) and on an
                       identified relationship (acme.vt.Price, under a maintained aggregate of acme.vt.PriceList),
                       and of datetimes (acme.vt.Shift)
  AcmeIdxFixture       acme_idx (acme_idx.py): acme.idx.Board, acme.idx.Pin and the relationship acme.idx.Mark
  AcmeIdxLateFixture   acme_idx_late (acme_idx.py; depends on acme_idx): ends of Mark indexed by pos and slot
  AcmeReclassFixture   acme_reclass (acme_reclass.py): acme.rc.S, a subtype of T and U, and acme.rc.Key(Co)

The module of the space tests/unit/valid_time_read.st reads (plan Task 13):

  AcmeT13Fixture       acme_t13 (tests/interop/py_rc6_valid_time.py ACME_T13): acme.t13.Holder, acme.t13.Kind and
                       the identified relationship acme.t13.Term with a period of dates, whose role holder has the
                       ordered inverse end terms

The modules the spaces of the checks set list (plan Task 15):

  AcmeRulesFixture     acme_rules (acme_rules.py; depends on acme_sales): a warned rule on acme.sales.Customer and
                       an audited one on acme.catalog.Product
  AcmeQtyReuseFixture, AcmeQtyLeafFixture, AcmeQtyBaseFixture
                       acme_qty_reuse, acme_qty_leaf and acme_qty_base (acme_qty.py; phase 5, Task 15): label
                       restated on acme.inv.Item, a subtype acme.kind.Leaf declaring note, note on acme.kind.Base
  AcmeVipRuleFixture   acme_vip_rule (acme_vip_rule.py; phase 5, Task 15): the structural not vip on
                       acme.sales.Customer
  DcBaseFixture, DcWonFixture, DcUnitFixture
                       dc_base, dc_won and dc_unit (acme_defchange.py): dc.Rep's computed pipeline, redefined by
                       dc_won, and dc.Deal's amount, given a unit by dc_unit
  DcdBaseFixture, DcdV2Fixture, DcdGovFixture, DcsBaseFixture, DcsV2Fixture, DcnBaseFixture, DcnSubFixture,
  DcnRichFixture, DcmBaseFixture, DcmLeafFixture, DcmMi1Fixture, DcmMi2Fixture, DcmRichFixture
                       the dcd_*, dcs_*, dcn_* and dcm_* modules (acme_defchange_more.py): a new default and a new
                       Python callable, governance only, a subtype's own restatement, empty and restating subtypes
                       under single and multiple inheritance (pyval and pyscore are defined in Python: S3-P)

The modules the spaces of the agent set list (plan Task 18):

  AcmeLeakyFixture     acme_leaky (semantic_modules/acme_leaky.py): leak.Org and leak.Person, a personal name read
                       by computed attributes that fail on it (Person.py is defined in Python: S3-P)
  AcmeKindsFixture     acme_kinds (semantic_modules/acme_kinds.py): acme.kinds.Thing and acme.kinds.Holder, a
                       derived field and an aggregate that compare a text with a number (D28)
  AcmeTightenFixture   acme_tighten (semantic_modules/acme_tighten.py; depends on acme_sales):
                       acme.sales.Customer.credit_limit redefined as secret
  AcmeCaveatsFixture   acme_caveats (semantic_modules/acme_caveats.py; depends on acme_sales):
                       acme.sales.OrderLine.amount redefined with a caveat
  AcmeRelFixture       acme_rel (semantic_modules/acme_rel_rules.py): acme.rel.Item, acme.rel.Place and the
                       relationship acme.rel.Stock with the structural invariant positive_qty (agent_fail_closed.st)

The modules the cases of group task11_rows list (phase 5, Task 11; tests/unit/semantic_checks_crossed.st):

  AcmeRelRestateFixture, AcmeRelBoundedFixture
                       acme_rel_restate and acme_rel_bounded (acme_rel_rules.py): positive_qty restated over
                       acme.rel.Stock, and acme.rel.Crate with the relationship Packed and its bounded inverse end
  AcmeTypedFixture, AcmeTypedWeightFixture
                       acme_typed and acme_typed_weight (acme_typed.py): value types enforced on Order.number,
                       Customer.note, Product.weight (decimal) and Product.ratio (float)
  AcmeCreditCapFixture acme_credit_cap (acme_credit_cap.py): the enforced invariant credit_limit <= 500
  AcmeInformativeFixture
                       acme_informative (acme_constraints.py): the invariant credit_margin, not enforced
  AcmeFavouritesFixture
                       acme_favourites (acme_constraints.py): Customer.favourites, an end 1..* (Task 16)"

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

"=== acme_qty_reuse, acme_qty_leaf, acme_qty_base (acme_qty.py; phase 5, Task 15) ================================"

PBModule subclass: #AcmeQtyReuseFixture.
AcmeQtyReuseFixture class >> moduleName ^ 'acme_qty_reuse'.
AcmeQtyReuseFixture class >> depends ^ #('acme_qty').
AcmeQtyReuseFixture class >> extensions ^ { AcmeQtyItemReuse }.

"acme_qty.py class ItemReuse(Extension): label restated on acme.inv.Item."
PBExtension subclass: #AcmeQtyItemReuse.
AcmeQtyItemReuse class >> extends ^ 'acme.inv.Item'.
AcmeQtyItemReuse class >> descriptors
  ^ { PBFieldDescriptor named: 'label' type: 'str' with: { 'meaning' -> 'The name printed on the item''s tag' } }.

PBModule subclass: #AcmeQtyLeafFixture.
AcmeQtyLeafFixture class >> moduleName ^ 'acme_qty_leaf'.
AcmeQtyLeafFixture class >> depends ^ #('acme_qty').
AcmeQtyLeafFixture class >> extensions ^ { AcmeQtyLeaf }.

"acme_qty.py class Leaf(Sub): a new subtype of acme.kind.Sub that declares note."
PBExtension subclass: #AcmeQtyLeaf.
AcmeQtyLeaf class >> typeName ^ 'acme.kind.Leaf'.
AcmeQtyLeaf class >> supertypes ^ #('acme.kind.Sub').
AcmeQtyLeaf class >> descriptors ^ { PBFieldDescriptor named: 'note' type: 'str' with: { 'meaning' -> 'A note on a leaf' } }.

PBModule subclass: #AcmeQtyBaseFixture.
AcmeQtyBaseFixture class >> moduleName ^ 'acme_qty_base'.
AcmeQtyBaseFixture class >> depends ^ #('acme_qty').
AcmeQtyBaseFixture class >> extensions ^ { AcmeQtyBaseNote }.

"acme_qty.py class BaseNote(Extension): note on the supertype acme.kind.Base."
PBExtension subclass: #AcmeQtyBaseNote.
AcmeQtyBaseNote class >> extends ^ 'acme.kind.Base'.
AcmeQtyBaseNote class >> descriptors
  ^ { PBFieldDescriptor named: 'note' type: 'str' with: { 'meaning' -> 'A note on any kind' } }.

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
        do: [:this | this with: { 'expedited' -> true } on: (this inherited: (PBCall selector: #value arguments: #()))] }.

PBModule subclass: #AcmeZlateFixture.
AcmeZlateFixture class >> moduleName ^ 'acme_zlate'.
AcmeZlateFixture class >> depends ^ #('acme_sales').
AcmeZlateFixture class >> extensions ^ { AcmeZlateNumber }.

"acme_zlate.py class LateNumber(Extension)."
PBExtension subclass: #AcmeZlateNumber.
AcmeZlateNumber class >> extends ^ 'acme.sales.Order'.
AcmeZlateNumber class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'label' -> 'Late no.' } }.

"=== acme_x_foo, acme_a_sub (acme_x_foo.py, acme_a_sub.py; phase 5, Task 13: concept names) ==========="

PBModule subclass: #AcmeXFooFixture.
AcmeXFooFixture class >> moduleName ^ 'acme_x_foo'.
AcmeXFooFixture class >> depends ^ #('acme_sales').
AcmeXFooFixture class >> extensions ^ { AcmeXFooAddFoo }.

"acme_x_foo.py class AddFoo(Extension)."
PBExtension subclass: #AcmeXFooAddFoo.
AcmeXFooAddFoo class >> extends ^ 'acme.sales.Order'.
AcmeXFooAddFoo class >> descriptors
  ^ { PBFieldDescriptor named: 'foo' type: 'int' with: { 'label' -> 'Foo of the order' } }.

PBModule subclass: #AcmeASubFixture.
AcmeASubFixture class >> moduleName ^ 'acme_a_sub'.
AcmeASubFixture class >> depends ^ #('acme_sales').
AcmeASubFixture class >> extensions ^ { AcmeASubFooOrder }.

"acme_a_sub.py class FooOrder(Order)."
PBExtension subclass: #AcmeASubFooOrder.
AcmeASubFooOrder class >> typeName ^ 'acme.sales.FooOrder'.
AcmeASubFooOrder class >> supertypes ^ #('acme.sales.Order').
AcmeASubFooOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'foo' type: 'int' with: { 'label' -> 'Foo of the subtype' } }.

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

"=== acme_ln (acme_lineage.py, plan Task 13) ======================================================"

PBModule subclass: #AcmeLnFixture.
AcmeLnFixture class >> moduleName ^ 'acme_ln'.
AcmeLnFixture class >> extensions
  ^ { AcmeLnPriceList. AcmeLnProduct. AcmeLnPrice. AcmeLnRate. AcmeLnContract. AcmeLnCustomer. AcmeLnQuote.
      AcmeLnSubscription }.

"acme_lineage.py class PriceList(DBObject)."
PBExtension subclass: #AcmeLnPriceList.
AcmeLnPriceList class >> typeName ^ 'acme.ln.PriceList'.
AcmeLnPriceList class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_lineage.py class Product(DBObject)."
PBExtension subclass: #AcmeLnProduct.
AcmeLnProduct class >> typeName ^ 'acme.ln.Product'.
AcmeLnProduct class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_lineage.py class Price(Relationship): identified, keyed by (pricelist, product), a period of dates."
PBRelationship subclass: #AcmeLnPrice.
AcmeLnPrice class >> typeName ^ 'acme.ln.Price'.
AcmeLnPrice class >> entity
  ^ { 'identified' -> true. 'key' -> #('pricelist' 'product').
      'validity' -> (PBValidity start: 'valid_from' end: 'valid_to' kind: 'date') }.
AcmeLnPrice class >> descriptors
  ^ { PBRoleDescriptor named: 'pricelist' target: 'acme.ln.PriceList' with: { 'inverse' -> 'prices' }.
      PBRoleDescriptor named: 'product' target: 'acme.ln.Product' with: { 'inverse' -> 'prices' }.
      PBFieldDescriptor named: 'price' type: 'int' }.

"acme_lineage.py class Rate(Relationship): identified, a period of datetimes (opens, closes)."
PBRelationship subclass: #AcmeLnRate.
AcmeLnRate class >> typeName ^ 'acme.ln.Rate'.
AcmeLnRate class >> entity
  ^ { 'identified' -> true. 'validity' -> (PBValidity start: 'opens' end: 'closes' kind: 'datetime') }.
AcmeLnRate class >> descriptors
  ^ { PBRoleDescriptor named: 'product' target: 'acme.ln.Product' with: { 'inverse' -> 'rates' }.
      PBRoleDescriptor named: 'pricelist' target: 'acme.ln.PriceList'.
      PBFieldDescriptor named: 'amount' type: 'int' }.

"acme_lineage.py class Contract(DBObject): an entity with a period of dates."
PBExtension subclass: #AcmeLnContract.
AcmeLnContract class >> typeName ^ 'acme.ln.Contract'.
AcmeLnContract class >> entity ^ { 'validity' -> (PBValidity start: 'valid_from' end: 'valid_to' kind: 'date') }.
AcmeLnContract class >> descriptors ^ { PBFieldDescriptor named: 'number' type: 'int' }.

"acme_lineage.py class Customer(DBObject): the lineage-bound one end contract."
PBExtension subclass: #AcmeLnCustomer.
AcmeLnCustomer class >> typeName ^ 'acme.ln.Customer'.
AcmeLnCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBRelationDescriptor named: 'contract' target: 'acme.ln.Contract'
        with: { 'cardinality' -> '0..1'. 'binding' -> 'lineage' } }.

"acme_lineage.py class Quote(Relationship): quoted bound by identity, standing by lineage."
PBRelationship subclass: #AcmeLnQuote.
AcmeLnQuote class >> typeName ^ 'acme.ln.Quote'.
AcmeLnQuote class >> entity ^ { 'identified' -> true }.
AcmeLnQuote class >> descriptors
  ^ { PBRoleDescriptor named: 'customer' target: 'acme.ln.Customer' with: { 'inverse' -> 'quotes' }.
      PBRoleDescriptor named: 'quoted' target: 'acme.ln.Price'.
      PBRoleDescriptor named: 'standing' target: 'acme.ln.Price' with: { 'binding' -> 'lineage' }.
      PBFieldDescriptor named: 'quantity' type: 'int' }.

"acme_lineage.py class Subscription(Relationship): rate bound by lineage."
PBRelationship subclass: #AcmeLnSubscription.
AcmeLnSubscription class >> typeName ^ 'acme.ln.Subscription'.
AcmeLnSubscription class >> entity ^ { 'identified' -> true }.
AcmeLnSubscription class >> descriptors
  ^ { PBRoleDescriptor named: 'customer' target: 'acme.ln.Customer' with: { 'inverse' -> 'subscriptions' }.
      PBRoleDescriptor named: 'rate' target: 'acme.ln.Rate' with: { 'binding' -> 'lineage' } }.

"=== acme_idn (acme_identified.py, plan Task 13) ==================================================="

PBModule subclass: #AcmeIdnFixture.
AcmeIdnFixture class >> moduleName ^ 'acme_idn'.
AcmeIdnFixture class >> extensions
  ^ { AcmeIdnOrder. AcmeIdnItem. AcmeIdnDepot. AcmeIdnLine. AcmeIdnShipment. AcmeIdnWatch }.

"acme_identified.py class Order(DBObject)."
PBExtension subclass: #AcmeIdnOrder.
AcmeIdnOrder class >> typeName ^ 'acme.idn.Order'.
AcmeIdnOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int'.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'maintained' -> true }.
      PBRelationDescriptor named: 'watchers' target: 'acme.idn.Item'
        with: { 'cardinality' -> 'many'. 'meaning' -> 'The items watched for the order' } }.

"acme_identified.py class Item(DBObject)."
PBExtension subclass: #AcmeIdnItem.
AcmeIdnItem class >> typeName ^ 'acme.idn.Item'.
AcmeIdnItem class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_identified.py class Depot(DBObject)."
PBExtension subclass: #AcmeIdnDepot.
AcmeIdnDepot class >> typeName ^ 'acme.idn.Depot'.
AcmeIdnDepot class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_identified.py class Line(Relationship): identified, keyed by (order, position); the descriptors in the class
 body's order, then the two rules of __constraints__."
PBRelationship subclass: #AcmeIdnLine.
AcmeIdnLine class >> typeName ^ 'acme.idn.Line'.
AcmeIdnLine class >> entity ^ { 'identified' -> true. 'key' -> #('order' 'position') }.
AcmeIdnLine class >> descriptors
  ^ { PBRoleDescriptor named: 'order' target: 'acme.idn.Order' with: { 'inverse' -> 'lines' }.
      PBRoleDescriptor named: 'item' target: 'acme.idn.Item' with: { 'inverse' -> 'lines'. 'index_by' -> #('order.number') }.
      PBFieldDescriptor named: 'position' type: 'int'.
      PBFieldDescriptor named: 'qty' type: 'int'.
      PBFieldDescriptor named: 'price' type: 'int'.
      PBComputedDescriptor named: 'amount' expression: 'qty * price'.
      PBInvariant expression: 'qty > 0'
        with: { 'name' -> 'positive_qty'. 'meaning' -> 'A line holds a positive quantity'.
                'message' -> 'The quantity {qty} is not positive' }.
      PBInvariant expression: 'price > 0'
        with: { 'name' -> 'priced'. 'meaning' -> 'A line has a price'. 'enforced' -> false. 'level' -> 'warned' } }.

"acme_identified.py class Shipment(Relationship): not identified; its role line targets the identified Line."
PBRelationship subclass: #AcmeIdnShipment.
AcmeIdnShipment class >> typeName ^ 'acme.idn.Shipment'.
AcmeIdnShipment class >> descriptors
  ^ { PBRoleDescriptor named: 'line' target: 'acme.idn.Line' with: { 'inverse' -> 'shipments' }.
      PBRoleDescriptor named: 'depot' target: 'acme.idn.Depot' with: { 'inverse' -> 'shipments' }.
      PBFieldDescriptor named: 'qty' type: 'int' }.

"acme_identified.py class Watch(Relationship): identified, no inverse."
PBRelationship subclass: #AcmeIdnWatch.
AcmeIdnWatch class >> typeName ^ 'acme.idn.Watch'.
AcmeIdnWatch class >> entity ^ { 'identified' -> true }.
AcmeIdnWatch class >> descriptors
  ^ { PBRoleDescriptor named: 'order' target: 'acme.idn.Order'.
      PBRoleDescriptor named: 'item' target: 'acme.idn.Item' }.

"=== acme_t13 (tests/interop/py_rc6_valid_time.py ACME_T13, plan Task 13) ========================

No rc6 module holds an ordered end whose members have periods; py_rc6_valid_time.py declares this one, so that rc6's
positions over the members read at a date are recorded."

PBModule subclass: #AcmeT13Fixture.
AcmeT13Fixture class >> moduleName ^ 'acme_t13'.
AcmeT13Fixture class >> extensions ^ { AcmeT13Holder. AcmeT13Kind. AcmeT13Term }.

"ACME_T13 class Holder(DBObject)."
PBExtension subclass: #AcmeT13Holder.
AcmeT13Holder class >> typeName ^ 'acme.t13.Holder'.
AcmeT13Holder class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"ACME_T13 class Kind(DBObject)."
PBExtension subclass: #AcmeT13Kind.
AcmeT13Kind class >> typeName ^ 'acme.t13.Kind'.
AcmeT13Kind class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"ACME_T13 class Term(Relationship): identified, a period of dates, the ordered inverse end terms of its holder."
PBRelationship subclass: #AcmeT13Term.
AcmeT13Term class >> typeName ^ 'acme.t13.Term'.
AcmeT13Term class >> entity
  ^ { 'identified' -> true. 'validity' -> (PBValidity start: 'valid_from' end: 'valid_to' kind: 'date') }.
AcmeT13Term class >> descriptors
  ^ { PBRoleDescriptor named: 'holder' target: 'acme.t13.Holder' with: { 'inverse' -> 'terms'. 'ordered' -> true }.
      PBRoleDescriptor named: 'kind' target: 'acme.t13.Kind'.
      PBFieldDescriptor named: 'n' type: 'int' }.

"=== acme_vt (acme_valid_time.py, plan Task 14a) =================================================="

PBModule subclass: #AcmeVtFixture.
AcmeVtFixture class >> moduleName ^ 'acme_vt'.
AcmeVtFixture class >> extensions
  ^ { AcmeVtCustomer. AcmeVtContract. AcmeVtPriceList. AcmeVtProduct. AcmeVtPrice. AcmeVtShift }.

"acme_valid_time.py class Customer(DBObject)."
PBExtension subclass: #AcmeVtCustomer.
AcmeVtCustomer class >> typeName ^ 'acme.vt.Customer'.
AcmeVtCustomer class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_valid_time.py class Contract(DBObject): a period of dates (Validity(): valid_from, valid_to)."
PBExtension subclass: #AcmeVtContract.
AcmeVtContract class >> typeName ^ 'acme.vt.Contract'.
AcmeVtContract class >> entity ^ { 'validity' -> PBValidity default }.
AcmeVtContract class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int'.
      PBFieldDescriptor named: 'fee' type: 'int'.
      PBRelationDescriptor named: 'customer' target: 'acme.vt.Customer'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'contracts' } }.

"acme_valid_time.py class PriceList(DBObject): the maintained aggregate price_total over prices."
PBExtension subclass: #AcmeVtPriceList.
AcmeVtPriceList class >> typeName ^ 'acme.vt.PriceList'.
AcmeVtPriceList class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBAggregateDescriptor named: 'price_total' with: { 'over' -> 'prices'. 'sum' -> 'price'. 'maintained' -> true } }.

"acme_valid_time.py class Product(DBObject)."
PBExtension subclass: #AcmeVtProduct.
AcmeVtProduct class >> typeName ^ 'acme.vt.Product'.
AcmeVtProduct class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_valid_time.py class Price(Relationship): identified, keyed by (pricelist, product), a period of dates on the
 fields it declares itself (starts, ends)."
PBRelationship subclass: #AcmeVtPrice.
AcmeVtPrice class >> typeName ^ 'acme.vt.Price'.
AcmeVtPrice class >> entity
  ^ { 'identified' -> true. 'key' -> #('pricelist' 'product').
      'validity' -> (PBValidity start: 'starts' end: 'ends' kind: 'date') }.
AcmeVtPrice class >> descriptors
  ^ { PBRoleDescriptor named: 'pricelist' target: 'acme.vt.PriceList' with: { 'inverse' -> 'prices' }.
      PBRoleDescriptor named: 'product' target: 'acme.vt.Product' with: { 'inverse' -> 'prices' }.
      PBFieldDescriptor named: 'price' type: 'int'.
      PBFieldDescriptor named: 'starts' type: 'date' with: { 'required' -> true }.
      PBFieldDescriptor named: 'ends' type: 'date' }.

"acme_valid_time.py class Shift(DBObject): a period of datetimes (opens, closes)."
PBExtension subclass: #AcmeVtShift.
AcmeVtShift class >> typeName ^ 'acme.vt.Shift'.
AcmeVtShift class >> entity ^ { 'validity' -> (PBValidity start: 'opens' end: 'closes' kind: 'datetime') }.
AcmeVtShift class >> descriptors ^ { PBFieldDescriptor named: 'crew' type: 'str' }.

"=== acme_idx, acme_idx_late (acme_idx.py, plan Task 14a) ========================================"

PBModule subclass: #AcmeIdxFixture.
AcmeIdxFixture class >> moduleName ^ 'acme_idx'.
AcmeIdxFixture class >> extensions ^ { AcmeIdxBoard. AcmeIdxPin. AcmeIdxMark }.

"acme_idx.py class Board(DBObject)."
PBExtension subclass: #AcmeIdxBoard.
AcmeIdxBoard class >> typeName ^ 'acme.idx.Board'.
AcmeIdxBoard class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_idx.py class Pin(DBObject)."
PBExtension subclass: #AcmeIdxPin.
AcmeIdxPin class >> typeName ^ 'acme.idx.Pin'.
AcmeIdxPin class >> descriptors ^ { PBFieldDescriptor named: 'colour' type: 'str' }.

"acme_idx.py class Mark(Relationship)."
PBRelationship subclass: #AcmeIdxMark.
AcmeIdxMark class >> typeName ^ 'acme.idx.Mark'.
AcmeIdxMark class >> descriptors
  ^ { PBRoleDescriptor named: 'board' target: 'acme.idx.Board' with: { 'inverse' -> 'marks' }.
      PBRoleDescriptor named: 'pin' target: 'acme.idx.Pin'.
      PBFieldDescriptor named: 'slot' type: 'int' with: { 'meaning' -> 'Where the mark sits on its board' } }.

PBModule subclass: #AcmeIdxLateFixture.
AcmeIdxLateFixture class >> moduleName ^ 'acme_idx_late'.
AcmeIdxLateFixture class >> depends ^ #('acme_idx').
AcmeIdxLateFixture class >> extensions ^ { AcmeIdxMarkRanked }.

"acme_idx.py class MarkRanked(Extension): ends indexed by the renamed name and by the alias."
PBExtension subclass: #AcmeIdxMarkRanked.
AcmeIdxMarkRanked class >> extends ^ 'acme.idx.Mark'.
AcmeIdxMarkRanked class >> descriptors
  ^ { PBRoleDescriptor named: 'ranked_on' target: 'acme.idx.Board' with: { 'inverse' -> 'ranked'. 'index_by' -> #('pos') }.
      PBRoleDescriptor named: 'listed_on' target: 'acme.idx.Board' with: { 'inverse' -> 'listed'. 'index_by' -> #('slot') } }.

"=== acme_reclass (acme_reclass.py, plan Task 14a) ================================================"

PBModule subclass: #AcmeReclassFixture.
AcmeReclassFixture class >> moduleName ^ 'acme_reclass'.
AcmeReclassFixture class >> extensions
  ^ { AcmeReclassT. AcmeReclassU. AcmeReclassS. AcmeReclassCo. AcmeReclassKey. AcmeReclassHolder }.

"acme_reclass.py class T(DBObject)."
PBExtension subclass: #AcmeReclassT.
AcmeReclassT class >> typeName ^ 'acme.rc.T'.
AcmeReclassT class >> descriptors ^ { PBFieldDescriptor named: 'label' type: 'str' }.

"acme_reclass.py class U(DBObject)."
PBExtension subclass: #AcmeReclassU.
AcmeReclassU class >> typeName ^ 'acme.rc.U'.
AcmeReclassU class >> descriptors ^ { PBFieldDescriptor named: 'x' type: 'int' }.

"acme_reclass.py class S(T, U)."
PBExtension subclass: #AcmeReclassS.
AcmeReclassS class >> typeName ^ 'acme.rc.S'.
AcmeReclassS class >> supertypes ^ #('acme.rc.T' 'acme.rc.U').
AcmeReclassS class >> descriptors ^ #().

"acme_reclass.py class Co(DBObject)."
PBExtension subclass: #AcmeReclassCo.
AcmeReclassCo class >> typeName ^ 'acme.rc.Co'.
AcmeReclassCo class >> descriptors ^ { PBFieldDescriptor named: 'nm' type: 'str' }.

"acme_reclass.py class Key(Co)."
PBExtension subclass: #AcmeReclassKey.
AcmeReclassKey class >> typeName ^ 'acme.rc.Key'.
AcmeReclassKey class >> supertypes ^ #('acme.rc.Co').
AcmeReclassKey class >> descriptors ^ #().

"acme_reclass.py class Holder(DBObject)."
PBExtension subclass: #AcmeReclassHolder.
AcmeReclassHolder class >> typeName ^ 'acme.rc.Holder'.
AcmeReclassHolder class >> descriptors
  ^ { PBRelationDescriptor named: 'acct' target: 'acme.rc.Key' with: { 'cardinality' -> '0..1' } }.

"=== acme_rules (acme_rules.py; plan Task 15) ======================================================"

PBModule subclass: #AcmeRulesFixture.
AcmeRulesFixture class >> moduleName ^ 'acme_rules'.
AcmeRulesFixture class >> depends ^ #('acme_sales').
AcmeRulesFixture class >> extensions ^ { AcmeRulesCustomer. AcmeRulesProduct }.

"acme_rules.py class CustomerRules(Extension): a warned rule."
PBExtension subclass: #AcmeRulesCustomer.
AcmeRulesCustomer class >> extends ^ 'acme.sales.Customer'.
AcmeRulesCustomer class >> descriptors
  ^ { PBInvariant expression: 'credit_limit <= 5000'
        with: { 'name' -> 'limit_cap'. 'meaning' -> 'A credit limit above 5000 needs a second approval'.
                'enforced' -> false. 'level' -> 'warned' } }.

"acme_rules.py class ProductRules(Extension): an audited rule."
PBExtension subclass: #AcmeRulesProduct.
AcmeRulesProduct class >> extends ^ 'acme.catalog.Product'.
AcmeRulesProduct class >> descriptors
  ^ { PBInvariant expression: 'list_price > 0'
        with: { 'name' -> 'positive_price'. 'meaning' -> 'A product has a positive list price'.
                'enforced' -> false. 'level' -> 'audited' } }.

"=== dc_base, dc_won and dc_unit (acme_defchange.py; plan Task 15) ================================="

PBModule subclass: #DcBaseFixture.
DcBaseFixture class >> moduleName ^ 'dc_base'.
DcBaseFixture class >> extensions ^ { DcRep. DcDeal }.

PBModule subclass: #DcWonFixture.
DcWonFixture class >> moduleName ^ 'dc_won'.
DcWonFixture class >> depends ^ #('dc_base').
DcWonFixture class >> extensions ^ { DcWonStaysIn }.

PBModule subclass: #DcUnitFixture.
DcUnitFixture class >> moduleName ^ 'dc_unit'.
DcUnitFixture class >> depends ^ #('dc_base').
DcUnitFixture class >> extensions ^ { DcAmountUnit }.

"acme_defchange.py class Rep(DBObject)."
PBExtension subclass: #DcRep.
DcRep class >> typeName ^ 'dc.Rep'.
DcRep class >> entity ^ { 'meaning' -> 'A sales rep who owns deals' }.
DcRep class >> descriptors
  ^ { PBFieldDescriptor named: 'login' type: 'str' with: { 'required' -> true. 'label' -> 'Login' }.
      PBRelationDescriptor named: 'deals' target: 'dc.Deal' with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'owner' }.
      PBAggregateDescriptor named: 'pipeline'
        with: { 'over' -> 'deals'. 'where' -> 'stage == ''open'''. 'sum' -> 'amount'.
                'meaning' -> 'The total amount of the rep''s open deals' } }.

"acme_defchange.py class Deal(DBObject)."
PBExtension subclass: #DcDeal.
DcDeal class >> typeName ^ 'dc.Deal'.
DcDeal class >> entity ^ { 'meaning' -> 'A possible sale' }.
DcDeal class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal' with: { 'required' -> true. 'meaning' -> 'The amount of the sale' }.
      PBFieldDescriptor named: 'stage' type: (PBEnum values: #('open' 'won' 'lost'))
        with: { 'default' -> 'open'. 'label' -> 'Stage' }.
      PBFieldDescriptor named: 'margin' type: 'decimal'
        with: { 'sensitivity' -> 'personal'. 'meaning' -> 'The rep''s margin on the deal' }.
      PBRelationDescriptor named: 'owner' target: 'dc.Rep' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'deals' } }.

"acme_defchange.py class WonStaysIn(Extension)."
PBExtension subclass: #DcWonStaysIn.
DcWonStaysIn class >> extends ^ 'dc.Rep'.
DcWonStaysIn class >> descriptors
  ^ { PBAggregateDescriptor named: 'pipeline'
        with: { 'over' -> 'deals'. 'where' -> 'stage != ''lost'''. 'sum' -> 'amount'.
                'meaning' -> 'The total amount of the rep''s deals that are not lost: a won deal stays in' } }.

"acme_defchange.py class AmountUnit(Extension)."
PBExtension subclass: #DcAmountUnit.
DcAmountUnit class >> extends ^ 'dc.Deal'.
DcAmountUnit class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:EUR'. 'meaning' -> 'The amount of the sale' } }.

"=== dcd_*, dcs_*, dcn_* and dcm_* (acme_defchange_more.py; plan Task 15) =========================="

PBModule subclass: #DcdBaseFixture.
DcdBaseFixture class >> moduleName ^ 'dcd_base'.
DcdBaseFixture class >> extensions ^ { DcdRep. DcdDeal }.

PBModule subclass: #DcdV2Fixture.
DcdV2Fixture class >> moduleName ^ 'dcd_v2'.
DcdV2Fixture class >> depends ^ #('dcd_base').
DcdV2Fixture class >> extensions ^ { DcdDealV2 }.

PBModule subclass: #DcdGovFixture.
DcdGovFixture class >> moduleName ^ 'dcd_gov'.
DcdGovFixture class >> depends ^ #('dcd_base').
DcdGovFixture class >> extensions ^ { DcdDealGovernance }.

PBModule subclass: #DcsBaseFixture.
DcsBaseFixture class >> moduleName ^ 'dcs_base'.
DcsBaseFixture class >> extensions ^ { DcsDeal. DcsBig }.

PBModule subclass: #DcsV2Fixture.
DcsV2Fixture class >> moduleName ^ 'dcs_v2'.
DcsV2Fixture class >> depends ^ #('dcs_base').
DcsV2Fixture class >> extensions ^ { DcsBigV2 }.

PBModule subclass: #DcnBaseFixture.
DcnBaseFixture class >> moduleName ^ 'dcn_base'.
DcnBaseFixture class >> extensions ^ { DcnDeal }.

PBModule subclass: #DcnSubFixture.
DcnSubFixture class >> moduleName ^ 'dcn_sub'.
DcnSubFixture class >> depends ^ #('dcn_base').
DcnSubFixture class >> extensions ^ { DcnBig }.

PBModule subclass: #DcnRichFixture.
DcnRichFixture class >> moduleName ^ 'dcn_rich'.
DcnRichFixture class >> depends ^ #('dcn_base').
DcnRichFixture class >> extensions ^ { DcnRich }.

PBModule subclass: #DcmBaseFixture.
DcmBaseFixture class >> moduleName ^ 'dcm_base'.
DcmBaseFixture class >> extensions ^ { DcmA. DcmB. DcmK }.

PBModule subclass: #DcmLeafFixture.
DcmLeafFixture class >> moduleName ^ 'dcm_leaf'.
DcmLeafFixture class >> depends ^ #('dcm_base').
DcmLeafFixture class >> extensions ^ { DcmC }.

PBModule subclass: #DcmMi1Fixture.
DcmMi1Fixture class >> moduleName ^ 'dcm_mi1'.
DcmMi1Fixture class >> depends ^ #('dcm_base').
DcmMi1Fixture class >> extensions ^ { DcmD }.

PBModule subclass: #DcmMi2Fixture.
DcmMi2Fixture class >> moduleName ^ 'dcm_mi2'.
DcmMi2Fixture class >> depends ^ #('dcm_base').
DcmMi2Fixture class >> extensions ^ { DcmE }.

PBModule subclass: #DcmRichFixture.
DcmRichFixture class >> moduleName ^ 'dcm_rich'.
DcmRichFixture class >> depends ^ #('dcm_base').
DcmRichFixture class >> extensions ^ { DcmF }.

"acme_defchange_more.py class Rep(DBObject)."
PBExtension subclass: #DcdRep.
DcdRep class >> typeName ^ 'dcd.Rep'.
DcdRep class >> descriptors
  ^ { PBFieldDescriptor named: 'login' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'deals' target: 'dcd.Deal' with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'owner' }.
      PBAggregateDescriptor named: 'pipeline' with: { 'over' -> 'deals'. 'where' -> 'stage == ''open'''. 'sum' -> 'amount' } }.

"acme_defchange_more.py class Deal(DBObject): pyval is defined in Python (S3-P)."
PBExtension subclass: #DcdDeal.
DcdDeal class >> typeName ^ 'dcd.Deal'.
DcdDeal class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal' with: { 'required' -> true }.
      PBFieldDescriptor named: 'stage' type: (PBEnum values: #('open' 'won' 'lost')) with: { 'default' -> 'open' }.
      PBComputedDescriptor named: 'pyval' languages: #('python') with: #().
      PBRelationDescriptor named: 'owner' target: 'dcd.Rep' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'deals' } }.

"acme_defchange_more.py class DealV2(Extension): a new default, a new Python callable."
PBExtension subclass: #DcdDealV2.
DcdDealV2 class >> extends ^ 'dcd.Deal'.
DcdDealV2 class >> descriptors
  ^ { PBFieldDescriptor named: 'stage' type: (PBEnum values: #('open' 'won' 'lost')) with: { 'default' -> 'won' }.
      PBComputedDescriptor named: 'pyval' languages: #('python') with: #() }.

"acme_defchange_more.py class DealGovernance(Extension): governance only."
PBExtension subclass: #DcdDealGovernance.
DcdDealGovernance class >> extends ^ 'dcd.Deal'.
DcdDealGovernance class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal'
        with: { 'required' -> true. 'sensitivity' -> 'secret'. 'certification' -> 'finance'. 'deprecated' -> true.
                'caveats' -> 'Before taxes' } }.

"acme_defchange_more.py class SubDeal(DBObject)."
PBExtension subclass: #DcsDeal.
DcsDeal class >> typeName ^ 'dcs.Deal'.
DcsDeal class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal' with: { 'required' -> true }.
      PBComputedDescriptor named: 'score' expression: 'amount * 1' }.

"acme_defchange_more.py class Big(SubDeal)."
PBExtension subclass: #DcsBig.
DcsBig class >> typeName ^ 'dcs.Big'.
DcsBig class >> supertypes ^ #('dcs.Deal').
DcsBig class >> descriptors ^ #().

"acme_defchange_more.py class BigV2(Extension)."
PBExtension subclass: #DcsBigV2.
DcsBigV2 class >> extends ^ 'dcs.Big'.
DcsBigV2 class >> descriptors ^ { PBComputedDescriptor named: 'score' expression: 'amount * 10' }.

"acme_defchange_more.py class NewDeal(DBObject): pyscore is defined in Python (S3-P)."
PBExtension subclass: #DcnDeal.
DcnDeal class >> typeName ^ 'dcn.Deal'.
DcnDeal class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal' with: { 'required' -> true }.
      PBComputedDescriptor named: 'pyscore' languages: #('python') with: #() }.

"acme_defchange_more.py class NewBig(NewDeal)."
PBExtension subclass: #DcnBig.
DcnBig class >> typeName ^ 'dcn.Big'.
DcnBig class >> supertypes ^ #('dcn.Deal').
DcnBig class >> descriptors ^ #().

"acme_defchange_more.py class NewRich(NewDeal)."
PBExtension subclass: #DcnRich.
DcnRich class >> typeName ^ 'dcn.Rich'.
DcnRich class >> supertypes ^ #('dcn.Deal').
DcnRich class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal' with: { 'required' -> true. 'unit' -> 'EUR' } }.

"acme_defchange_more.py class MidA(DBObject)."
PBExtension subclass: #DcmA.
DcmA class >> typeName ^ 'dcm.A'.
DcmA class >> descriptors
  ^ { PBFieldDescriptor named: 'amount' type: 'decimal' with: { 'required' -> true }.
      PBComputedDescriptor named: 'score' expression: 'amount * 1' }.

"acme_defchange_more.py class MidB(MidA)."
PBExtension subclass: #DcmB.
DcmB class >> typeName ^ 'dcm.B'.
DcmB class >> supertypes ^ #('dcm.A').
DcmB class >> descriptors ^ { PBComputedDescriptor named: 'score' expression: 'amount * 10' }.

"acme_defchange_more.py class MidK(MidA)."
PBExtension subclass: #DcmK.
DcmK class >> typeName ^ 'dcm.K'.
DcmK class >> supertypes ^ #('dcm.A').
DcmK class >> descriptors ^ #().

"acme_defchange_more.py class MidC(MidB)."
PBExtension subclass: #DcmC.
DcmC class >> typeName ^ 'dcm.C'.
DcmC class >> supertypes ^ #('dcm.B').
DcmC class >> descriptors ^ #().

"acme_defchange_more.py class MidD(MidB, MidK)."
PBExtension subclass: #DcmD.
DcmD class >> typeName ^ 'dcm.D'.
DcmD class >> supertypes ^ #('dcm.B' 'dcm.K').
DcmD class >> descriptors ^ #().

"acme_defchange_more.py class MidE(MidK, MidB)."
PBExtension subclass: #DcmE.
DcmE class >> typeName ^ 'dcm.E'.
DcmE class >> supertypes ^ #('dcm.K' 'dcm.B').
DcmE class >> descriptors ^ #().

"acme_defchange_more.py class MidF(MidB)."
PBExtension subclass: #DcmF.
DcmF class >> typeName ^ 'dcm.F'.
DcmF class >> supertypes ^ #('dcm.B').
DcmF class >> descriptors ^ { PBComputedDescriptor named: 'score' expression: 'amount * 100' }.

"=== acme_leaky, acme_kinds, acme_tighten, acme_caveats (tests/unit/semantic_modules, plan Task 18) ======"

PBModule subclass: #AcmeLeakyFixture.
AcmeLeakyFixture class >> moduleName ^ 'acme_leaky'.
AcmeLeakyFixture class >> extensions ^ { AcmeLeakyOrg. AcmeLeakyPerson }.

"acme_leaky.py class Org(DBObject)."
PBExtension subclass: #AcmeLeakyOrg.
AcmeLeakyOrg class >> typeName ^ 'leak.Org'.
AcmeLeakyOrg class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBComputedDescriptor named: 'oops' expression: 'name + 1'.
      PBRelationDescriptor named: 'people' target: 'leak.Person'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'org' } }.

"acme_leaky.py class Person(DBObject): py is defined in Python (S3-P)."
PBExtension subclass: #AcmeLeakyPerson.
AcmeLeakyPerson class >> typeName ^ 'leak.Person'.
AcmeLeakyPerson class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'sensitivity' -> 'personal' }.
      PBComputedDescriptor named: 'bad' expression: 'name + 1'.
      PBComputedDescriptor named: 'py' languages: #('python') with: #().
      PBRelationDescriptor named: 'org' target: 'leak.Org'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'people' } }.

PBModule subclass: #AcmeKindsFixture.
AcmeKindsFixture class >> moduleName ^ 'acme_kinds'.
AcmeKindsFixture class >> extensions ^ { AcmeKindsThing. AcmeKindsHolder }.

"acme_kinds.py class Thing(DBObject)."
PBExtension subclass: #AcmeKindsThing.
AcmeKindsThing class >> typeName ^ 'acme.kinds.Thing'.
AcmeKindsThing class >> descriptors
  ^ { PBFieldDescriptor named: 'code' type: 'str'.
      PBComputedDescriptor named: 'is_five' expression: #('==' #('attr' 'code') #('const' 5)).
      PBRelationDescriptor named: 'holder' target: 'acme.kinds.Holder'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'things' } }.

"acme_kinds.py class Holder(DBObject)."
PBExtension subclass: #AcmeKindsHolder.
AcmeKindsHolder class >> typeName ^ 'acme.kinds.Holder'.
AcmeKindsHolder class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBRelationDescriptor named: 'things' target: 'acme.kinds.Thing'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'holder' }.
      PBAggregateDescriptor named: 'fives'
        with: { 'over' -> 'things'. 'count' -> true. 'where' -> #('==' #('attr' 'code') #('const' 5)) } }.

PBModule subclass: #AcmeTightenFixture.
AcmeTightenFixture class >> moduleName ^ 'acme_tighten'.
AcmeTightenFixture class >> depends ^ #('acme_sales').
AcmeTightenFixture class >> extensions ^ { AcmeTightenCredit }.

"acme_tighten.py class TightenCredit(Extension)."
PBExtension subclass: #AcmeTightenCredit.
AcmeTightenCredit class >> extends ^ 'acme.sales.Customer'.
AcmeTightenCredit class >> descriptors
  ^ { PBFieldDescriptor named: 'credit_limit' type: 'decimal' with: { 'sensitivity' -> 'secret' } }.

PBModule subclass: #AcmeCaveatsFixture.
AcmeCaveatsFixture class >> moduleName ^ 'acme_caveats'.
AcmeCaveatsFixture class >> depends ^ #('acme_sales').
AcmeCaveatsFixture class >> extensions ^ { AcmeCaveatsAmount }.

"acme_caveats.py class AmountCaveat(Extension)."
PBExtension subclass: #AcmeCaveatsAmount.
AcmeCaveatsAmount class >> extends ^ 'acme.sales.OrderLine'.
AcmeCaveatsAmount class >> descriptors
  ^ { PBComputedDescriptor named: 'amount' expression: 'quantity * price'
        with: { 'unit' -> 'currency:order'. 'caveats' -> 'Excludes taxes and discounts' } }.

"=== acme_rel (acme_rel_rules.py) ==============================================================="

PBModule subclass: #AcmeRelFixture.
AcmeRelFixture class >> moduleName ^ 'acme_rel'.
AcmeRelFixture class >> extensions ^ { AcmeRelItem. AcmeRelPlace. AcmeRelStock }.

"acme_rel_rules.py class Item(DBObject). The intent's body unrelates the item's stocks through its context, as rc6's
 does (phase 5, Task 11)."
PBExtension subclass: #AcmeRelItem.
AcmeRelItem class >> typeName ^ 'acme.rel.Item'.
AcmeRelItem class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBIntent named: 'clear_stock'
        with: { 'meaning' -> 'Remove every stock of the item' }
        do: [:this | ((this get: this) stocks) asArray do: [:atom | this unrelate: atom with: #()]. nil] }.

"acme_rel_rules.py class Place(DBObject)."
PBExtension subclass: #AcmeRelPlace.
AcmeRelPlace class >> typeName ^ 'acme.rel.Place'.
AcmeRelPlace class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_rel_rules.py class Stock(Relationship)."
PBRelationship subclass: #AcmeRelStock.
AcmeRelStock class >> typeName ^ 'acme.rel.Stock'.
AcmeRelStock class >> descriptors
  ^ { PBRoleDescriptor named: 'item' target: 'acme.rel.Item' with: { 'inverse' -> 'stocks' }.
      PBRoleDescriptor named: 'place' target: 'acme.rel.Place' with: { 'inverse' -> 'stocks' }.
      PBFieldDescriptor named: 'qty' type: 'int'.
      PBInvariant expression: 'qty > 0'
        with: { 'name' -> 'positive_qty'. 'meaning' -> 'A stock holds a positive quantity'.
                'message' -> 'The quantity {qty} is not positive' } }.

"=== acme_float_field, acme_half_surface (acme_ill_kinded.py) ====================================="

PBModule subclass: #AcmeFloatFieldFixture.
AcmeFloatFieldFixture class >> moduleName ^ 'acme_float_field'.
AcmeFloatFieldFixture class >> depends ^ #('acme_sales').
AcmeFloatFieldFixture class >> extensions ^ { AcmeFloatFieldSurface }.

"acme_ill_kinded.py class FloatField(Extension)."
PBExtension subclass: #AcmeFloatFieldSurface.
AcmeFloatFieldSurface class >> extends ^ 'acme.sales.Customer'.
AcmeFloatFieldSurface class >> descriptors
  ^ { PBFieldDescriptor named: 'surface' type: 'float'
        with: { 'meaning' -> 'The floor area of the customer''s shop' } }.

PBModule subclass: #AcmeHalfSurfaceFixture.
AcmeHalfSurfaceFixture class >> moduleName ^ 'acme_half_surface'.
AcmeHalfSurfaceFixture class >> depends ^ #('acme_float_field').
AcmeHalfSurfaceFixture class >> extensions ^ { AcmeHalfSurfaceHalf }.

"acme_ill_kinded.py class HalfSurface(Extension)."
PBExtension subclass: #AcmeHalfSurfaceHalf.
AcmeHalfSurfaceHalf class >> extends ^ 'acme.sales.Customer'.
AcmeHalfSurfaceHalf class >> descriptors
  ^ { PBComputedDescriptor named: 'half' expression: 'surface / 2' with: { 'meaning' -> 'Half the floor area' } }.

"=== acme_vt_late (acme_valid_time.py; depends on acme_vt; phase 5, Task 10) ======================"

PBModule subclass: #AcmeVtLateFixture.
AcmeVtLateFixture class >> moduleName ^ 'acme_vt_late'.
AcmeVtLateFixture class >> depends ^ #('acme_vt').
AcmeVtLateFixture class >> extensions ^ { AcmeVtProductPeriod }.

"acme_valid_time.py class ProductPeriod(Extension): gives the stored type acme.vt.Product a period (Validity())."
PBExtension subclass: #AcmeVtProductPeriod.
AcmeVtProductPeriod class >> extends ^ 'acme.vt.Product'.
AcmeVtProductPeriod class >> entity ^ { 'validity' -> PBValidity default }.
AcmeVtProductPeriod class >> descriptors ^ #().

"=== acme_idn_plain, acme_idn_flip (acme_identified.py; phase 5, Task 10) ========================="

PBModule subclass: #AcmeIdnPlainFixture.
AcmeIdnPlainFixture class >> moduleName ^ 'acme_idn_plain'.
AcmeIdnPlainFixture class >> extensions ^ { AcmeIdnBin. AcmeIdnTool. AcmeIdnPick }.

"acme_identified.py class Bin(DBObject)."
PBExtension subclass: #AcmeIdnBin.
AcmeIdnBin class >> typeName ^ 'acme.idn.Bin'.
AcmeIdnBin class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_identified.py class Tool(DBObject)."
PBExtension subclass: #AcmeIdnTool.
AcmeIdnTool class >> typeName ^ 'acme.idn.Tool'.
AcmeIdnTool class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_identified.py class Pick(Relationship): not identified; its atoms live in Bin.picks."
PBRelationship subclass: #AcmeIdnPick.
AcmeIdnPick class >> typeName ^ 'acme.idn.Pick'.
AcmeIdnPick class >> descriptors
  ^ { PBRoleDescriptor named: 'bin' target: 'acme.idn.Bin' with: { 'inverse' -> 'picks' }.
      PBRoleDescriptor named: 'tool' target: 'acme.idn.Tool'.
      PBFieldDescriptor named: 'qty' type: 'int' }.

PBModule subclass: #AcmeIdnFlipFixture.
AcmeIdnFlipFixture class >> moduleName ^ 'acme_idn_flip'.
AcmeIdnFlipFixture class >> depends ^ #('acme_idn_plain').
AcmeIdnFlipFixture class >> extensions ^ { AcmeIdnPickIdentified }.

"acme_identified.py class PickIdentified(Extension): makes acme.idn.Pick identified."
PBExtension subclass: #AcmeIdnPickIdentified.
AcmeIdnPickIdentified class >> extends ^ 'acme.idn.Pick'.
AcmeIdnPickIdentified class >> entity ^ { 'identified' -> true }.
AcmeIdnPickIdentified class >> descriptors ^ #().

"=== acme_keyed (acme_keyed.py; phase 5, Task 10) ================================================="

PBModule subclass: #AcmeKeyedFixture.
AcmeKeyedFixture class >> moduleName ^ 'acme_keyed'.
AcmeKeyedFixture class >> extensions ^ { AcmeKeyedMaker. AcmeKeyedItem. AcmeKeyedPlacement. AcmeKeyedShelf }.

"acme_keyed.py class Maker(DBObject)."
PBExtension subclass: #AcmeKeyedMaker.
AcmeKeyedMaker class >> typeName ^ 'acme.keyed.Maker'.
AcmeKeyedMaker class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'items' target: 'acme.keyed.Item'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'maker' }.
      PBRelationDescriptor named: 'tagged' target: 'acme.keyed.Item'
        with: { 'cardinality' -> 'many-to-many'. 'index_by' -> #('weight') } }.

"acme_keyed.py class Item(DBObject)."
PBExtension subclass: #AcmeKeyedItem.
AcmeKeyedItem class >> typeName ^ 'acme.keyed.Item'.
AcmeKeyedItem class >> descriptors
  ^ { PBFieldDescriptor named: 'weight' type: 'int' with: { 'required' -> true }.
      PBRelationDescriptor named: 'shelf' target: 'acme.keyed.Shelf'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'items' } }.

"acme_keyed.py class Placement(Relationship): the role shelf indexes its inverse end by slot."
PBRelationship subclass: #AcmeKeyedPlacement.
AcmeKeyedPlacement class >> typeName ^ 'acme.keyed.Placement'.
AcmeKeyedPlacement class >> descriptors
  ^ { PBRoleDescriptor named: 'shelf' target: 'acme.keyed.Shelf' with: { 'inverse' -> 'placements'. 'index_by' -> #('slot') }.
      PBRoleDescriptor named: 'item' target: 'acme.keyed.Item' with: { 'inverse' -> 'placements' }.
      PBFieldDescriptor named: 'slot' type: 'int' with: { 'required' -> true } }.

"acme_keyed.py class Shelf(DBObject): items keyed by maker.name; two maintained aggregates over them."
PBExtension subclass: #AcmeKeyedShelf.
AcmeKeyedShelf class >> typeName ^ 'acme.keyed.Shelf'.
AcmeKeyedShelf class >> descriptors
  ^ { PBFieldDescriptor named: 'label' type: 'str'.
      PBRelationDescriptor named: 'items' target: 'acme.keyed.Item'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'shelf'. 'index_by' -> #('maker.name') }.
      PBAggregateDescriptor named: 'weight' with: { 'over' -> 'items'. 'sum' -> 'weight'. 'maintained' -> true }.
      PBAggregateDescriptor named: 'count' with: { 'over' -> 'items'. 'count' -> true. 'maintained' -> true } }.

"=== acme_rel_base, acme_rel_positive (acme_rel_rules.py; phase 5, Task 10) ======================="

PBModule subclass: #AcmeRelBaseFixture.
AcmeRelBaseFixture class >> moduleName ^ 'acme_rel_base'.
AcmeRelBaseFixture class >> extensions ^ { AcmeRelGood. AcmeRelDepot. AcmeRelLot }.

"acme_rel_rules.py class Good(DBObject). Its intent unrelates the good's lots through its context, as rc6's does
 (phase 5, Task 11)."
PBExtension subclass: #AcmeRelGood.
AcmeRelGood class >> typeName ^ 'acme.rel.Good'.
AcmeRelGood class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBIntent named: 'clear_lots'
        with: { 'meaning' -> 'Remove every lot of the good' }
        do: [:this | ((this get: this) lots) asArray do: [:atom | this unrelate: atom with: #()]. nil] }.

"acme_rel_rules.py class Depot(DBObject)."
PBExtension subclass: #AcmeRelDepot.
AcmeRelDepot class >> typeName ^ 'acme.rel.Depot'.
AcmeRelDepot class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_rel_rules.py class Lot(Relationship): no rule."
PBRelationship subclass: #AcmeRelLot.
AcmeRelLot class >> typeName ^ 'acme.rel.Lot'.
AcmeRelLot class >> descriptors
  ^ { PBRoleDescriptor named: 'good' target: 'acme.rel.Good' with: { 'inverse' -> 'lots' }.
      PBRoleDescriptor named: 'depot' target: 'acme.rel.Depot' with: { 'inverse' -> 'lots' }.
      PBFieldDescriptor named: 'qty' type: 'int' }.

"acme_rel_warned (acme_rel_rules.py LotWarned; phase 5, Task 15): qty > 0 at the level warned on acme.rel.Lot."
PBModule subclass: #AcmeRelWarnedFixture.
AcmeRelWarnedFixture class >> moduleName ^ 'acme_rel_warned'.
AcmeRelWarnedFixture class >> depends ^ #('acme_rel_base').
AcmeRelWarnedFixture class >> extensions ^ { AcmeRelLotWarned }.

PBExtension subclass: #AcmeRelLotWarned.
AcmeRelLotWarned class >> extends ^ 'acme.rel.Lot'.
AcmeRelLotWarned class >> descriptors
  ^ { PBInvariant expression: 'qty > 0' with: { 'name' -> 'warned_lot'. 'meaning' -> 'A lot holds a positive quantity'.
      'enforced' -> false. 'level' -> 'warned' } }.

PBModule subclass: #AcmeRelPositiveFixture.
AcmeRelPositiveFixture class >> moduleName ^ 'acme_rel_positive'.
AcmeRelPositiveFixture class >> depends ^ #('acme_rel_base').
AcmeRelPositiveFixture class >> extensions ^ { AcmeRelLotPositive }.

"acme_rel_rules.py class LotPositive(Extension): the structural invariant qty > 0 on the stored relationship."
PBExtension subclass: #AcmeRelLotPositive.
AcmeRelLotPositive class >> extends ^ 'acme.rel.Lot'.
AcmeRelLotPositive class >> descriptors
  ^ { PBInvariant expression: 'qty > 0'
        with: { 'name' -> 'positive_lot'. 'meaning' -> 'A lot holds a positive quantity' } }.

"=== acme_rel_small (acme_vip_rule.py; phase 5, Task 13) ===================================================="

PBModule subclass: #AcmeRelSmallFixture.
AcmeRelSmallFixture class >> moduleName ^ 'acme_rel_small'.
AcmeRelSmallFixture class >> depends ^ #('acme_rel_base').
AcmeRelSmallFixture class >> extensions ^ { AcmeRelLotSmall }.

"acme_vip_rule.py class LotSmallRule(Extension): the structural invariant small (a defined concept a statement
 states) on the relationship acme.rel.Lot, enforced on its atoms."
PBExtension subclass: #AcmeRelLotSmall.
AcmeRelLotSmall class >> extends ^ 'acme.rel.Lot'.
AcmeRelLotSmall class >> descriptors
  ^ { PBInvariant expression: 'small' with: { 'name' -> 'small_only'. 'meaning' -> 'A lot is small' } }.

"=== acme_vip_rule (acme_vip_rule.py; phase 5, Task 15) =========================================================="

PBModule subclass: #AcmeVipRuleFixture.
AcmeVipRuleFixture class >> moduleName ^ 'acme_vip_rule'.
AcmeVipRuleFixture class >> depends ^ #('acme_sales').
AcmeVipRuleFixture class >> extensions ^ { AcmeVipRuleCustomer }.

"acme_vip_rule.py class CustomerVipRule(Extension): the structural invariant not vip (vip is a defined concept a
 statement states) on acme.sales.Customer."
PBExtension subclass: #AcmeVipRuleCustomer.
AcmeVipRuleCustomer class >> extends ^ 'acme.sales.Customer'.
AcmeVipRuleCustomer class >> descriptors
  ^ { PBInvariant expression: 'not vip' with: { 'name' -> 'installed_no_vip'. 'meaning' -> 'No customer is a VIP' } }.

"=== acme_rel_restate, acme_rel_bounded (acme_rel_rules.py); acme_typed, acme_typed_weight (acme_typed.py);
 acme_credit_cap (acme_credit_cap.py); acme_informative (acme_constraints.py) (phase 5, Task 11) ==="

PBModule subclass: #AcmeRelRestateFixture.
AcmeRelRestateFixture class >> moduleName ^ 'acme_rel_restate'.
AcmeRelRestateFixture class >> depends ^ #('acme_rel_positive').
AcmeRelRestateFixture class >> extensions ^ { AcmeRelLotRestated }.

"acme_rel_rules.py class LotRestated(Extension): positive_lot stated again."
PBExtension subclass: #AcmeRelLotRestated.
AcmeRelLotRestated class >> extends ^ 'acme.rel.Lot'.
AcmeRelLotRestated class >> descriptors
  ^ { PBInvariant expression: 'qty > 0'
        with: { 'name' -> 'positive_lot'. 'meaning' -> 'A lot holds a positive quantity' } }.

PBModule subclass: #AcmeRelBoundedFixture.
AcmeRelBoundedFixture class >> moduleName ^ 'acme_rel_bounded'.
AcmeRelBoundedFixture class >> depends ^ #('acme_rel').
AcmeRelBoundedFixture class >> extensions ^ { AcmeRelCrate. AcmeRelPacked }.

"acme_rel_rules.py class Crate(DBObject)."
PBExtension subclass: #AcmeRelCrate.
AcmeRelCrate class >> typeName ^ 'acme.rel.Crate'.
AcmeRelCrate class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

"acme_rel_rules.py class Packed(Relationship): a crate's contents are 1..*."
PBRelationship subclass: #AcmeRelPacked.
AcmeRelPacked class >> typeName ^ 'acme.rel.Packed'.
AcmeRelPacked class >> descriptors
  ^ { PBRoleDescriptor named: 'crate' target: 'acme.rel.Crate'
        with: { 'inverse' -> 'contents'. 'inverse_cardinality' -> '1..*' }.
      PBRoleDescriptor named: 'item' target: 'acme.rel.Item' with: { 'inverse' -> 'packings' } }.

PBModule subclass: #AcmeTypedFixture.
AcmeTypedFixture class >> moduleName ^ 'acme_typed'.
AcmeTypedFixture class >> depends ^ #('acme_sales').
AcmeTypedFixture class >> extensions ^ { AcmeTypedOrderNumber. AcmeTypedCustomerNote }.

"acme_typed.py class OrderNumber(Extension): the order's number restated, an int."
PBExtension subclass: #AcmeTypedOrderNumber.
AcmeTypedOrderNumber class >> extends ^ 'acme.sales.Order'.
AcmeTypedOrderNumber class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Order number' } }.

"acme_typed.py class CustomerNote(Extension)."
PBExtension subclass: #AcmeTypedCustomerNote.
AcmeTypedCustomerNote class >> extends ^ 'acme.sales.Customer'.
AcmeTypedCustomerNote class >> descriptors
  ^ { PBFieldDescriptor named: 'note' type: 'str' with: { 'meaning' -> 'A note about the customer' } }.

PBModule subclass: #AcmeTypedWeightFixture.
AcmeTypedWeightFixture class >> moduleName ^ 'acme_typed_weight'.
AcmeTypedWeightFixture class >> depends ^ #('acme_sales').
AcmeTypedWeightFixture class >> extensions ^ { AcmeTypedProductWeight }.

"acme_typed.py class ProductWeight(Extension): a decimal weight and a float ratio."
PBExtension subclass: #AcmeTypedProductWeight.
AcmeTypedProductWeight class >> extends ^ 'acme.catalog.Product'.
AcmeTypedProductWeight class >> descriptors
  ^ { PBFieldDescriptor named: 'weight' type: 'decimal' with: { 'meaning' -> 'The weight of one unit, in kilograms' }.
      PBFieldDescriptor named: 'ratio' type: 'float' with: { 'meaning' -> 'The share of the weight that is packaging' } }.

PBModule subclass: #AcmeCreditCapFixture.
AcmeCreditCapFixture class >> moduleName ^ 'acme_credit_cap'.
AcmeCreditCapFixture class >> depends ^ #('acme_sales').
AcmeCreditCapFixture class >> extensions ^ { AcmeCreditCap }.

"acme_credit_cap.py class CreditCap(Extension): the enforced invariant credit_limit <= 500."
PBExtension subclass: #AcmeCreditCap.
AcmeCreditCap class >> extends ^ 'acme.sales.Customer'.
AcmeCreditCap class >> descriptors
  ^ { PBInvariant expression: 'credit_limit <= 500'
        with: { 'meaning' -> 'A customer''s credit is capped at 500'. 'enforced' -> true.
                'message' -> 'The credit limit is over the cap' } }.

PBModule subclass: #AcmeInformativeFixture.
AcmeInformativeFixture class >> moduleName ^ 'acme_informative'.
AcmeInformativeFixture class >> depends ^ #('acme_sales').
AcmeInformativeFixture class >> extensions ^ { AcmeInformativeMargin }.

"acme_constraints.py class CustomerMargin(Extension): an invariant declared enforced=False."
PBExtension subclass: #AcmeInformativeMargin.
AcmeInformativeMargin class >> extends ^ 'acme.sales.Customer'.
AcmeInformativeMargin class >> descriptors
  ^ { PBInvariant expression: 'committed <= credit_limit - 50'
        with: { 'name' -> 'credit_margin'. 'enforced' -> false.
                'meaning' -> 'A customer should keep a margin of 50 below its credit limit'.
                'message' -> '{customer} is {excess} into its margin' } }.

"=== acme_favourites (acme_constraints.py; phase 5, Task 16) ==="

PBModule subclass: #AcmeFavouritesFixture.
AcmeFavouritesFixture class >> moduleName ^ 'acme_favourites'.
AcmeFavouritesFixture class >> depends ^ #('acme_sales').
AcmeFavouritesFixture class >> extensions ^ { AcmeFavouritesCustomer }.

"acme_constraints.py class CustomerFavourites(Extension): a 1..* end."
PBExtension subclass: #AcmeFavouritesCustomer.
AcmeFavouritesCustomer class >> extends ^ 'acme.sales.Customer'.
AcmeFavouritesCustomer class >> descriptors
  ^ { PBRelationDescriptor named: 'favourites' target: 'acme.catalog.Product' with: { 'cardinality' -> '1..*' } }.
