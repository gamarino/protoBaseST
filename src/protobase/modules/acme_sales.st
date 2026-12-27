"-- modules/acme_sales.st: the registry module acme_sales --

proto_db v2.0.0rc6 docs/kit/semantic/acme_sales.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): the semantic demo's sales model, a company, its customers with a credit
limit, its products, and orders with lines. proto_db imports it as docs.kit.semantic.acme_sales through a runtime's
modules_mapping; here the module is this file's class. Each extension class is one Python class of the module, in
its order; its comment cites the lines it ports.

  AcmeSalesModule      the module acme_sales (acme_sales.py:19), no dependencies
  AcmeSalesCompany     acme.core.Company (:22-27)
  AcmeSalesCustomer    acme.sales.Customer, with one enforced invariant (:30-47)
  AcmeSalesProduct     acme.catalog.Product (:50-57)
  AcmeSalesOrderLine   acme.sales.OrderLine, a relationship type (:60-69)
  AcmeSalesOrder       acme.sales.Order, with two intents (:72-95)

The intents follow S1's argument rule: confirm takes no parameter ([:this | ...]); add_line takes three, the
product in arg and quantity and price in the keyword Dictionary ([:this :product :keywords | ...]). Through a view
a call is bound first and refused with proto_db's bind error when it does not bind, then refused as proto_db
refuses a call off a semantic session (PBIntent >> value:value:, bind:); both texts equal proto_db's for the calls
the method-answer vectors record (tests/conformance/rc6_method_answers.st: confirm and add_line well-formed, and
each with a missing argument, too many positional arguments, an unexpected keyword or a repeated argument).
Run in a semantic session over a transaction (phase 5, Task 11; intents.st), each block's first argument is the
PBIntentContext of the running intent (G8, decision P5-20), as proto_db's body reaches its effect through
intent_context() (R278): add_line relates an acme.sales.OrderLine through the context, the context naming the order
where proto_db passes self (SessionContext._entity), and answers nil, as proto_db's body returns None; confirm
answers the record with its state changed (this with: {...}), as proto_db's self.with_(state=...), which updates
the order. Neither method builds a text answer. Computed and Aggregate descriptors keep their
expression texts; computing them is phase 3 (P2-15)."

Import from: 'protobase'.

PBModule subclass: #AcmeSalesModule.
AcmeSalesModule class >> moduleName  ^ 'acme_sales'.
AcmeSalesModule class >> depends     ^ #().
AcmeSalesModule class >> extensions
  ^ { AcmeSalesCompany. AcmeSalesCustomer. AcmeSalesProduct. AcmeSalesOrderLine. AcmeSalesOrder }.

"acme_sales.py:22-27 (class Company(DBObject))."
PBExtension subclass: #AcmeSalesCompany.
AcmeSalesCompany class >> typeName ^ 'acme.core.Company'.
AcmeSalesCompany class >> entity
  ^ { 'meaning' -> 'The company that sells: it has customers, products and orders'. 'label' -> 'Company'.
      'key' -> #('name') }.
AcmeSalesCompany class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' } }.

"acme_sales.py:30-47 (class Customer(DBObject)): the descriptors in the class body's order, then the invariant of
 __constraints__ (:42-47)."
PBExtension subclass: #AcmeSalesCustomer.
AcmeSalesCustomer class >> typeName ^ 'acme.sales.Customer'.
AcmeSalesCustomer class >> entity
  ^ { 'meaning' -> 'A customer of the company'. 'label' -> 'Customer'. 'key' -> #('name') }.
AcmeSalesCustomer class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'
        with: { 'required' -> true. 'label' -> 'Name'. 'sensitivity' -> 'personal' }.
      PBFieldDescriptor named: 'credit_limit' type: 'decimal'
        with: { 'unit' -> 'currency:company'. 'meaning' -> 'The credit limit in force' }.
      PBRelationDescriptor named: 'company' target: 'acme.core.Company'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'customers' }.
      PBRelationDescriptor named: 'orders' target: 'acme.sales.Order'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'customer' }.
      PBAggregateDescriptor named: 'committed'
        with: { 'over' -> 'orders'. 'where' -> 'state != ''cancelled'''. 'sum' -> 'total'. 'maintained' -> true.
                'unit' -> 'currency:company'.
                'meaning' -> 'The total of the customer''s orders that are not cancelled' }.
      PBInvariant expression: 'committed <= credit_limit'
        with: { 'meaning' -> 'A customer cannot have open orders above its credit limit'. 'enforced' -> true.
                'message' -> 'The order exceeds the credit limit of {customer} by {excess}' } }.

"acme_sales.py:50-57 (class Product(DBObject))."
PBExtension subclass: #AcmeSalesProduct.
AcmeSalesProduct class >> typeName ^ 'acme.catalog.Product'.
AcmeSalesProduct class >> entity
  ^ { 'meaning' -> 'A product the company sells'. 'label' -> 'Product'. 'key' -> #('name') }.
AcmeSalesProduct class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBFieldDescriptor named: 'list_price' type: 'decimal'
        with: { 'unit' -> 'currency:company'. 'meaning' -> 'The current price of the product' }.
      PBRelationDescriptor named: 'company' target: 'acme.core.Company'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'products' } }.

"acme_sales.py:60-69 (class OrderLine(Relationship))."
PBRelationship subclass: #AcmeSalesOrderLine.
AcmeSalesOrderLine class >> typeName ^ 'acme.sales.OrderLine'.
AcmeSalesOrderLine class >> entity
  ^ { 'meaning' -> 'A product included in an order, with the agreed terms' }.
AcmeSalesOrderLine class >> descriptors
  ^ { PBRoleDescriptor named: 'order' target: 'acme.sales.Order' with: { 'inverse' -> 'lines'. 'ordered' -> true }.
      PBRoleDescriptor named: 'product' target: 'acme.catalog.Product'
        with: { 'inverse' -> 'order_lines'. 'index_by' -> #('order.date'). 'binding' -> 'version' }.
      PBFieldDescriptor named: 'quantity' type: 'decimal' with: { 'required' -> true. 'unit' -> 'unit:product' }.
      PBFieldDescriptor named: 'price' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:order'.
                'meaning' -> 'The unit price agreed at the sale; not the product''s current price' }.
      PBComputedDescriptor named: 'amount' expression: 'quantity * price' with: { 'unit' -> 'currency:order' } }.

"acme_sales.py:72-95 (class Order(DBObject)): the descriptors and the intents add_line (:86-91) and confirm
 (:93-95) in the class body's order. lines names its relationship type by its declaration class, as Python's
 RelationTo(OrderLine, ...) names it by the class."
PBExtension subclass: #AcmeSalesOrder.
AcmeSalesOrder class >> typeName ^ 'acme.sales.Order'.
AcmeSalesOrder class >> entity
  ^ { 'meaning' -> 'A customer''s order to the company; open, confirmed or cancelled'.
      'label' -> 'Order'. 'synonyms' -> #('purchase order'). 'key' -> #('company' 'number') }.
AcmeSalesOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int'
        with: { 'required' -> true. 'label' -> 'Number'. 'meaning' -> 'Sequential per company, assigned at creation' }.
      PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed' 'cancelled'))
        with: { 'default' -> 'open' }.
      PBFieldDescriptor named: 'date' type: 'date'.
      PBRelationDescriptor named: 'company' target: 'acme.core.Company'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationDescriptor named: 'customer' target: 'acme.sales.Customer'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationToDescriptor named: 'lines' target: AcmeSalesOrderLine with: { 'role' -> 'order'. 'ordered' -> true }.
      PBAggregateDescriptor named: 'total'
        with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'maintained' -> true. 'unit' -> 'currency:order' }.
      PBIntent named: 'add_line'
        with: { 'meaning' -> 'Add a product to the order with an agreed quantity and price'.
                'commutes_with' -> #('add_line' 'remove_line').
                'parameters' -> { 'product' -> 'acme.catalog.Product'. 'quantity' -> 'decimal'.
                                  'price' -> 'decimal' } }
        do: [:this :product :keywords |
          this relate: 'acme.sales.OrderLine' with: { 'order' -> this. 'product' -> product.
            'quantity' -> (keywords at: 'quantity'). 'price' -> (keywords at: 'price') }.
          nil].
      PBIntent named: 'confirm'
        with: { 'meaning' -> 'Confirm the order; it accepts no new lines afterwards'.
                'requires' -> 'state == ''open''' }
        do: [:this | this with: { 'state' -> 'confirmed' }] }.
