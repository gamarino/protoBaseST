"_rc6_catalog_fixture.st: the registry modules of the rc6 catalog vector, as module classes (a helper).

proto_db v2.0.0rc6 tests/conformance/catalog_fixture.py declares the model of the catalog vector
(catalog_model.json) in two registry modules: conformance.catalog_base (the customer) and
conformance.catalog_sales, which depends on it (the product, the order line, the order, the rush order and
the sales extension of the customer). They are written here in the declaration spelling S1-D (plan phase 2,
Task 9d; decision P2-11): a module class per module, an extension class per Python class, in the order the
Python module declares them (catalog_fixture.py:24-102):

  Customer     (:24-32)   ConformanceCatalogBaseCustomer, a type declaration
  Product      (:35-42)   ConformanceCatalogSalesProduct, a type declaration
  OrderLine    (:45-54)   ConformanceCatalogSalesOrderLine, a relationship type (PBRelationship)
  Order        (:57-79)   ConformanceCatalogSalesOrder, a type declaration with two intents
  RushOrder    (:82-87)   ConformanceCatalogSalesRushOrder, whose supertype is the order (Python: a subclass)
  CustomerSales (:90-102) ConformanceCatalogSalesCustomer, a plain extension of the customer with an invariant

PBCatalogItems moduleItem:in: of each module equals the module's item in catalog_model.json
(tests/conformance/rc6_catalog_modules.st). The intents' blocks follow S1's argument rule; through a view an
intent is refused (running one is phase 5).

  Rc6CatalogFixture moduleClasses     PBBaseModule and the two module classes
  Rc6CatalogFixture directory         a PBModuleDirectory of the three (PBModuleDirectory modules:)
  Rc6CatalogFixture registry          the registry of base, conformance.catalog_base and
                                      conformance.catalog_sales built from that directory"

Import from: 'protobase'.

"--- conformance.catalog_base (catalog_fixture.py:21) ---"
PBModule subclass: #ConformanceCatalogBaseModule.
ConformanceCatalogBaseModule class >> moduleName  ^ 'conformance.catalog_base'.
ConformanceCatalogBaseModule class >> extensions  ^ { ConformanceCatalogBaseCustomer }.

"catalog_fixture.py:24-32."
PBExtension subclass: #ConformanceCatalogBaseCustomer.
ConformanceCatalogBaseCustomer class >> typeName ^ 'conformance.sales.Customer'.
ConformanceCatalogBaseCustomer class >> entity
  ^ { 'meaning' -> 'A customer of the company'. 'label' -> 'Customer'. 'key' -> #('name') }.
ConformanceCatalogBaseCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'
        with: { 'required' -> true. 'label' -> 'Name'. 'sensitivity' -> 'personal'. 'ext' -> { 'ui.width' -> 40 } }.
      PBFieldDescriptor named: 'credit_limit' type: 'decimal'
        with: { 'unit' -> 'currency:company'. 'meaning' -> 'The credit limit in force' } }.

"--- conformance.catalog_sales (catalog_fixture.py:22) ---"
PBModule subclass: #ConformanceCatalogSalesModule.
ConformanceCatalogSalesModule class >> moduleName  ^ 'conformance.catalog_sales'.
ConformanceCatalogSalesModule class >> depends     ^ #('conformance.catalog_base').
ConformanceCatalogSalesModule class >> extensions
  ^ { ConformanceCatalogSalesProduct. ConformanceCatalogSalesOrderLine. ConformanceCatalogSalesOrder.
      ConformanceCatalogSalesRushOrder. ConformanceCatalogSalesCustomer }.

"catalog_fixture.py:35-42."
PBExtension subclass: #ConformanceCatalogSalesProduct.
ConformanceCatalogSalesProduct class >> typeName ^ 'conformance.sales.Product'.
ConformanceCatalogSalesProduct class >> entity
  ^ { 'meaning' -> 'A product the company sells'. 'label' -> 'Product'. 'key' -> #('name') }.
ConformanceCatalogSalesProduct class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBFieldDescriptor named: 'list_price' type: 'decimal'
        with: { 'unit' -> 'currency:company'. 'meaning' -> 'The current price of the product' } }.

"catalog_fixture.py:45-54."
PBRelationship subclass: #ConformanceCatalogSalesOrderLine.
ConformanceCatalogSalesOrderLine class >> typeName ^ 'conformance.sales.OrderLine'.
ConformanceCatalogSalesOrderLine class >> entity
  ^ { 'meaning' -> 'A product included in an order, with the agreed terms' }.
ConformanceCatalogSalesOrderLine class >> descriptors
  ^ { PBRoleDescriptor named: 'order' target: 'conformance.sales.Order' with: { 'inverse' -> 'lines'. 'ordered' -> true }.
      PBRoleDescriptor named: 'product' target: 'conformance.sales.Product'
        with: { 'index_by' -> #('order.date'). 'binding' -> 'version' }.
      PBFieldDescriptor named: 'quantity' type: 'decimal' with: { 'required' -> true. 'unit' -> 'unit:product' }.
      PBFieldDescriptor named: 'price' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:order'.
                'meaning' -> 'The unit price agreed at the sale; not the product''s current price'.
                'caveats' -> 'Taxes are not included' }.
      PBComputedDescriptor named: 'amount' expression: 'quantity * price' }.

"catalog_fixture.py:57-79."
PBExtension subclass: #ConformanceCatalogSalesOrder.
ConformanceCatalogSalesOrder class >> typeName ^ 'conformance.sales.Order'.
ConformanceCatalogSalesOrder class >> entity
  ^ { 'meaning' -> 'A customer''s order; open, confirmed or cancelled'. 'label' -> 'Order'.
      'synonyms' -> #('purchase order'). 'key' -> #('customer' 'number') }.
ConformanceCatalogSalesOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int'
        with: { 'required' -> true. 'label' -> 'Number'. 'meaning' -> 'Sequential per customer, assigned at creation'.
                'examples' -> #(1001) }.
      PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed' 'cancelled')) with: { 'default' -> 'open' }.
      PBFieldDescriptor named: 'date' type: 'date' with: { 'indexed' -> true }.
      PBRelationDescriptor named: 'customer' target: 'conformance.sales.Customer'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationToDescriptor named: 'lines' target: ConformanceCatalogSalesOrderLine
        with: { 'role' -> 'order'. 'ordered' -> true }.
      PBAggregateDescriptor named: 'total'
        with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'maintained' -> true. 'unit' -> 'currency:order' }.
      PBIntent named: 'add_line'
        with: { 'meaning' -> 'Add a product to the order with an agreed quantity and price'.
                'commutes_with' -> #('add_line').
                'parameters' -> { 'product' -> 'conformance.sales.Product'. 'quantity' -> 'decimal'. 'price' -> 'decimal' } }
        do: [:this :product :keywords | nil].
      PBIntent named: 'confirm'
        with: { 'meaning' -> 'Confirm the order; it accepts no new lines afterwards'. 'requires' -> 'state == ''open''' }
        do: [:this | this record with: 'state' value: 'confirmed'] }.

"catalog_fixture.py:82-87 (class RushOrder(Order): its supertype)."
PBExtension subclass: #ConformanceCatalogSalesRushOrder.
ConformanceCatalogSalesRushOrder class >> typeName   ^ 'conformance.sales.RushOrder'.
ConformanceCatalogSalesRushOrder class >> supertypes ^ #('conformance.sales.Order').
ConformanceCatalogSalesRushOrder class >> entity
  ^ { 'meaning' -> 'An order delivered before the others'. 'label' -> 'Rush order' }.
ConformanceCatalogSalesRushOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'priority' type: 'int' }.

"catalog_fixture.py:90-102 (class CustomerSales(Extension))."
PBExtension subclass: #ConformanceCatalogSalesCustomer.
ConformanceCatalogSalesCustomer class >> extends ^ 'conformance.sales.Customer'.
ConformanceCatalogSalesCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'credit_limit' type: 'decimal' with: { 'label' -> 'Credit limit' }.
      PBRelationDescriptor named: 'orders' target: 'conformance.sales.Order'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'customer' }.
      PBAggregateDescriptor named: 'committed'
        with: { 'over' -> 'orders'. 'sum' -> 'total'. 'where' -> 'state != ''cancelled'''. 'maintained' -> true.
                'unit' -> 'currency:company' }.
      PBInvariant expression: 'committed <= credit_limit'
        with: { 'name' -> 'credit_limit_respected'. 'meaning' -> 'A customer cannot have orders above its credit limit'.
                'message' -> 'The order exceeds the credit limit of {entity} by {excess}' } }.

Object subclass: #Rc6CatalogFixture.

Rc6CatalogFixture class >> moduleClasses
  ^ { PBBaseModule. ConformanceCatalogBaseModule. ConformanceCatalogSalesModule }.

Rc6CatalogFixture class >> directory
  ^ PBModuleDirectory modules: self moduleClasses.

Rc6CatalogFixture class >> registry
  ^ PBRegistry build: #('base' 'conformance.catalog_base' 'conformance.catalog_sales') from: self directory.
