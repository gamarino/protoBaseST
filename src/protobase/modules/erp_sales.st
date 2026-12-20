"-- modules/erp_sales.st: the registry module erp_sales --

proto_db v2.0.0rc6 examples/tutorial/erp_sales.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): the sales side of the semantic ERP, twenty types declared beside erp_model's
six, so that several role paths connect the same entities. It is the schema of proto_db's agent experiment and of
the richer models of chapter 13 of its semantic model tutorial: an abstract and complete party, disjoint subtypes,
the enforced enumeration erp.OrderState with a lifecycle, the described enumeration erp.Carrier, and collection
cardinalities (an order has one or more lines, a delivery from 1 to 20 packages). Each extension class is one
Python class of the module, in its order; a Python subclass of another type of the module (class Company(Party))
names that type among its supertypes.

  ErpSalesModule          the module erp_sales (erp_sales.py:38), depends on erp_model
  ErpSalesBusinessUnit    erp.BusinessUnit (:41-50)
  ErpSalesCountry         erp.Country (:53-59)
  ErpSalesCurrency        erp.Currency (:62-69)
  ErpSalesParty           erp.Party, abstract and complete (:72-79)
  ErpSalesCompany         erp.Company, a party (:82-88)
  ErpSalesKeyAccount      erp.KeyAccount, a company (:91-96)
  ErpSalesDistributor     erp.Distributor, a company (:99-103)
  ErpSalesIndividual      erp.Individual, a party (:106-110)
  ErpSalesAddress         erp.Address (:113-119)
  ErpSalesProduct         erp.Product (:122-128)
  ErpSalesPriceList       erp.PriceList (:131-137)
  ErpSalesPriceListItem   erp.PriceListItem, a relationship type (:140-146)
  ErpSalesSalesOrder      erp.SalesOrder (:149-169)
  ErpSalesOrderLine       erp.OrderLine, a relationship type (:172-181)
  ErpSalesInvoice         erp.Invoice (:184-193)
  ErpSalesPayment         erp.Payment (:196-204)
  ErpSalesWarehouse       erp.Warehouse (:207-214)
  ErpSalesStockMove       erp.StockMove (:217-224)
  ErpSalesDelivery        erp.Delivery (:227-237)
  ErpSalesPackage         erp.Package (:240-246)"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpSalesModule.
ErpSalesModule class >> moduleName  ^ 'erp_sales'.
ErpSalesModule class >> depends     ^ #('erp_model').
ErpSalesModule class >> extensions
  ^ { ErpSalesBusinessUnit. ErpSalesCountry. ErpSalesCurrency. ErpSalesParty. ErpSalesCompany. ErpSalesKeyAccount.
      ErpSalesDistributor. ErpSalesIndividual. ErpSalesAddress. ErpSalesProduct. ErpSalesPriceList.
      ErpSalesPriceListItem. ErpSalesSalesOrder. ErpSalesOrderLine. ErpSalesInvoice. ErpSalesPayment.
      ErpSalesWarehouse. ErpSalesStockMove. ErpSalesDelivery. ErpSalesPackage }.

"erp_sales.py:41-50 (class BusinessUnit(DBObject))."
PBExtension subclass: #ErpSalesBusinessUnit.
ErpSalesBusinessUnit class >> typeName ^ 'erp.BusinessUnit'.
ErpSalesBusinessUnit class >> entity
  ^ { 'meaning' -> 'A division of the company that sells on its own account'. 'label' -> 'Business unit'.
      'key' -> #('name') }.
ErpSalesBusinessUnit class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBFieldDescriptor named: 'sales_basis' type: (PBEnum values: #('orders' 'invoices'))
        with: { 'required' -> true.
                'meaning' -> 'What the unit counts as its sales: the orders it books or the invoices it issues' }.
      PBRelationDescriptor named: 'orders' target: 'erp.SalesOrder'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'business_unit' }.
      PBRelationDescriptor named: 'invoices' target: 'erp.Invoice'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'business_unit' } }.

"erp_sales.py:53-59 (class Country(DBObject))."
PBExtension subclass: #ErpSalesCountry.
ErpSalesCountry class >> typeName ^ 'erp.Country'.
ErpSalesCountry class >> entity
  ^ { 'meaning' -> 'A country where the company has customers or warehouses'. 'label' -> 'Country'.
      'key' -> #('code') }.
ErpSalesCountry class >> descriptors
  ^ { PBFieldDescriptor named: 'code' type: 'str' with: { 'required' -> true. 'label' -> 'Code' }.
      PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' } }.

"erp_sales.py:62-69 (class Currency(DBObject))."
PBExtension subclass: #ErpSalesCurrency.
ErpSalesCurrency class >> typeName ^ 'erp.Currency'.
ErpSalesCurrency class >> entity
  ^ { 'meaning' -> 'A currency in which prices are listed'. 'label' -> 'Currency'. 'key' -> #('code') }.
ErpSalesCurrency class >> descriptors
  ^ { PBFieldDescriptor named: 'code' type: 'str' with: { 'required' -> true. 'label' -> 'Code' }.
      PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBRelationDescriptor named: 'price_lists' target: 'erp.PriceList'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'currency' } }.

"erp_sales.py:72-79 (class Party(DBObject)): never created as a bare party, and every party is one of its
 subtypes."
PBExtension subclass: #ErpSalesParty.
ErpSalesParty class >> typeName ^ 'erp.Party'.
ErpSalesParty class >> entity
  ^ { 'meaning' -> 'Someone the company does business with'. 'label' -> 'Party'. 'abstract' -> true.
      'complete' -> true }.
ErpSalesParty class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBRelationDescriptor named: 'addresses' target: 'erp.Address'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'party' } }.

"erp_sales.py:82-88 (class Company(Party))."
PBExtension subclass: #ErpSalesCompany.
ErpSalesCompany class >> typeName   ^ 'erp.Company'.
ErpSalesCompany class >> supertypes ^ #('erp.Party').
ErpSalesCompany class >> entity
  ^ { 'meaning' -> 'A company that buys from us'. 'label' -> 'Company'. 'disjoint_with' -> #('erp.Individual') }.
ErpSalesCompany class >> descriptors
  ^ { PBRelationDescriptor named: 'orders' target: 'erp.SalesOrder'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'customer' }.
      PBRelationDescriptor named: 'payments' target: 'erp.Payment'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'company' } }.

"erp_sales.py:91-96 (class KeyAccount(Company))."
PBExtension subclass: #ErpSalesKeyAccount.
ErpSalesKeyAccount class >> typeName   ^ 'erp.KeyAccount'.
ErpSalesKeyAccount class >> supertypes ^ #('erp.Company').
ErpSalesKeyAccount class >> entity
  ^ { 'meaning' -> 'A customer company managed by a dedicated account manager'. 'label' -> 'Key account'.
      'disjoint_with' -> #('erp.Distributor') }.
ErpSalesKeyAccount class >> descriptors
  ^ { PBFieldDescriptor named: 'account_manager' type: 'str'
        with: { 'label' -> 'Account manager'. 'sensitivity' -> 'personal' } }.

"erp_sales.py:99-103 (class Distributor(Company))."
PBExtension subclass: #ErpSalesDistributor.
ErpSalesDistributor class >> typeName   ^ 'erp.Distributor'.
ErpSalesDistributor class >> supertypes ^ #('erp.Company').
ErpSalesDistributor class >> entity
  ^ { 'meaning' -> 'A company that resells our products'. 'label' -> 'Distributor' }.
ErpSalesDistributor class >> descriptors
  ^ { PBFieldDescriptor named: 'territory' type: 'str' with: { 'label' -> 'Territory' } }.

"erp_sales.py:106-110 (class Individual(Party))."
PBExtension subclass: #ErpSalesIndividual.
ErpSalesIndividual class >> typeName   ^ 'erp.Individual'.
ErpSalesIndividual class >> supertypes ^ #('erp.Party').
ErpSalesIndividual class >> entity
  ^ { 'meaning' -> 'A private person who buys from us'. 'label' -> 'Individual' }.
ErpSalesIndividual class >> descriptors
  ^ { PBFieldDescriptor named: 'email' type: 'str' with: { 'label' -> 'Email'. 'sensitivity' -> 'personal' } }.

"erp_sales.py:113-119 (class Address(DBObject))."
PBExtension subclass: #ErpSalesAddress.
ErpSalesAddress class >> typeName ^ 'erp.Address'.
ErpSalesAddress class >> entity
  ^ { 'meaning' -> 'A postal address of a party'. 'label' -> 'Address' }.
ErpSalesAddress class >> descriptors
  ^ { PBFieldDescriptor named: 'street' type: 'str' with: { 'required' -> true. 'label' -> 'Street' }.
      PBFieldDescriptor named: 'city' type: 'str' with: { 'required' -> true. 'label' -> 'City' }.
      PBRelationDescriptor named: 'country' target: 'erp.Country'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'addresses' } }.

"erp_sales.py:122-128 (class Product(DBObject))."
PBExtension subclass: #ErpSalesProduct.
ErpSalesProduct class >> typeName ^ 'erp.Product'.
ErpSalesProduct class >> entity
  ^ { 'meaning' -> 'A product the company sells'. 'label' -> 'Product'. 'key' -> #('name') }.
ErpSalesProduct class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBFieldDescriptor named: 'sku' type: 'str' with: { 'label' -> 'SKU' } }.

"erp_sales.py:131-137 (class PriceList(DBObject))."
PBExtension subclass: #ErpSalesPriceList.
ErpSalesPriceList class >> typeName ^ 'erp.PriceList'.
ErpSalesPriceList class >> entity
  ^ { 'meaning' -> 'The current prices of the products, in one currency'. 'label' -> 'Price list'.
      'key' -> #('name') }.
ErpSalesPriceList class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBRelationDescriptor named: 'currency' target: 'erp.Currency'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'price_lists' } }.

"erp_sales.py:140-146 (class PriceListItem(Relationship))."
PBRelationship subclass: #ErpSalesPriceListItem.
ErpSalesPriceListItem class >> typeName ^ 'erp.PriceListItem'.
ErpSalesPriceListItem class >> entity
  ^ { 'meaning' -> 'The price of a product in a price list' }.
ErpSalesPriceListItem class >> descriptors
  ^ { PBRoleDescriptor named: 'price_list' target: 'erp.PriceList' with: { 'inverse' -> 'items' }.
      PBRoleDescriptor named: 'product' target: 'erp.Product' with: { 'inverse' -> 'price_items' }.
      PBFieldDescriptor named: 'price' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:price_list'.
                'meaning' -> 'The current price of the product; orders keep the price agreed at their sale' } }.

"erp_sales.py:149-169 (class SalesOrder(DBObject)). The codes of the state (:157-161): A active, H on hold for
 credit, X cancelled, C closed; X and C are final (no transition leaves them)."
PBExtension subclass: #ErpSalesSalesOrder.
ErpSalesSalesOrder class >> typeName ^ 'erp.SalesOrder'.
ErpSalesSalesOrder class >> entity
  ^ { 'meaning' -> 'An order of a customer company, for one business unit'. 'label' -> 'Sales order'.
      'synonyms' -> #('order'). 'key' -> #('number') }.
ErpSalesSalesOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Number' }.
      PBFieldDescriptor named: 'date' type: 'date' with: { 'label' -> 'Date' }.
      PBFieldDescriptor named: 'state'
        type: (PBEnum values: #('A' 'H' 'X' 'C') with: { 'name' -> 'erp.OrderState'. 'enforced' -> true })
        with: { 'default' -> 'A'. 'transitions' -> { 'A' -> #('H' 'X' 'C'). 'H' -> #('A' 'X') } }.
      PBRelationDescriptor named: 'customer' target: 'erp.Company'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationDescriptor named: 'contact' target: 'erp.Person'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationDescriptor named: 'opportunity' target: 'erp.Opportunity'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationDescriptor named: 'business_unit' target: 'erp.BusinessUnit'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBRelationToDescriptor named: 'lines' target: 'erp.OrderLine'
        with: { 'role' -> 'order'. 'ordered' -> true. 'cardinality' -> '1..*' }.
      PBAggregateDescriptor named: 'total'
        with: { 'over' -> 'lines'. 'sum' -> 'amount'. 'maintained' -> true. 'unit' -> 'currency:order' }.
      PBRelationDescriptor named: 'invoices' target: 'erp.Invoice'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'order' }.
      PBRelationDescriptor named: 'deliveries' target: 'erp.Delivery'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'order' } }.

"erp_sales.py:172-181 (class OrderLine(Relationship)): one line per product on an order (its key)."
PBRelationship subclass: #ErpSalesOrderLine.
ErpSalesOrderLine class >> typeName ^ 'erp.OrderLine'.
ErpSalesOrderLine class >> entity
  ^ { 'meaning' -> 'A product on an order, with the terms agreed at the sale'. 'key' -> #('order' 'product') }.
ErpSalesOrderLine class >> descriptors
  ^ { PBRoleDescriptor named: 'order' target: 'erp.SalesOrder'
        with: { 'inverse' -> 'lines'. 'ordered' -> true. 'inverse_cardinality' -> '1..*' }.
      PBRoleDescriptor named: 'product' target: 'erp.Product' with: { 'inverse' -> 'order_lines' }.
      PBFieldDescriptor named: 'quantity' type: 'decimal' with: { 'required' -> true. 'unit' -> 'unit:product' }.
      PBFieldDescriptor named: 'agreed_price' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:order'.
                'meaning' -> 'The unit price agreed at the sale; not the product''s current price' }.
      PBComputedDescriptor named: 'amount' expression: 'quantity * agreed_price' with: { 'unit' -> 'currency:order' } }.

"erp_sales.py:184-193 (class Invoice(DBObject))."
PBExtension subclass: #ErpSalesInvoice.
ErpSalesInvoice class >> typeName ^ 'erp.Invoice'.
ErpSalesInvoice class >> entity
  ^ { 'meaning' -> 'A bill sent to a customer for an order'. 'label' -> 'Invoice'. 'key' -> #('number') }.
ErpSalesInvoice class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Number' }.
      PBFieldDescriptor named: 'date' type: 'date' with: { 'label' -> 'Date' }.
      PBFieldDescriptor named: 'amount' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:order'. 'meaning' -> 'The amount billed' }.
      PBRelationDescriptor named: 'order' target: 'erp.SalesOrder'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'invoices' }.
      PBRelationDescriptor named: 'business_unit' target: 'erp.BusinessUnit'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'invoices' } }.

"erp_sales.py:196-204 (class Payment(DBObject)): currency is an ISO 4217 code, the unit of amount; a payment may
 not settle one invoice (invoice is 0..1, with no inverse)."
PBExtension subclass: #ErpSalesPayment.
ErpSalesPayment class >> typeName ^ 'erp.Payment'.
ErpSalesPayment class >> entity
  ^ { 'meaning' -> 'Money received from a company'. 'label' -> 'Payment' }.
ErpSalesPayment class >> descriptors
  ^ { PBFieldDescriptor named: 'date' type: 'date' with: { 'label' -> 'Date' }.
      PBFieldDescriptor named: 'amount' type: 'decimal' with: { 'required' -> true. 'unit' -> 'currency:currency' }.
      PBFieldDescriptor named: 'currency' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'company' target: 'erp.Company'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'payments' }.
      PBRelationDescriptor named: 'invoice' target: 'erp.Invoice' with: { 'cardinality' -> '0..1' } }.

"erp_sales.py:207-214 (class Warehouse(DBObject))."
PBExtension subclass: #ErpSalesWarehouse.
ErpSalesWarehouse class >> typeName ^ 'erp.Warehouse'.
ErpSalesWarehouse class >> entity
  ^ { 'meaning' -> 'A place where products are stored and shipped from'. 'label' -> 'Warehouse'. 'key' -> #('name') }.
ErpSalesWarehouse class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBRelationDescriptor named: 'country' target: 'erp.Country'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'warehouses' }.
      PBRelationDescriptor named: 'moves' target: 'erp.StockMove'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'warehouse' } }.

"erp_sales.py:217-224 (class StockMove(DBObject))."
PBExtension subclass: #ErpSalesStockMove.
ErpSalesStockMove class >> typeName ^ 'erp.StockMove'.
ErpSalesStockMove class >> entity
  ^ { 'meaning' -> 'A movement of a product into or out of a warehouse'. 'label' -> 'Stock move' }.
ErpSalesStockMove class >> descriptors
  ^ { PBFieldDescriptor named: 'date' type: 'date' with: { 'label' -> 'Date' }.
      PBFieldDescriptor named: 'quantity' type: 'decimal' with: { 'required' -> true. 'unit' -> 'unit:product' }.
      PBRelationDescriptor named: 'product' target: 'erp.Product'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'moves' }.
      PBRelationDescriptor named: 'warehouse' target: 'erp.Warehouse'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'moves' } }.

"erp_sales.py:227-237 (class Delivery(DBObject)): carrier is a described enumeration, published with its values and
 not enforced (:232-234)."
PBExtension subclass: #ErpSalesDelivery.
ErpSalesDelivery class >> typeName ^ 'erp.Delivery'.
ErpSalesDelivery class >> entity
  ^ { 'meaning' -> 'A shipment of an order, in packages'. 'label' -> 'Delivery' }.
ErpSalesDelivery class >> descriptors
  ^ { PBFieldDescriptor named: 'date' type: 'date' with: { 'label' -> 'Date' }.
      PBFieldDescriptor named: 'carrier'
        type: (PBEnum values: #('truck' 'rail' 'air')
          with: { 'name' -> 'erp.Carrier'. 'meaning' -> 'How a delivery travels' }).
      PBRelationDescriptor named: 'order' target: 'erp.SalesOrder'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'deliveries' }.
      PBRelationDescriptor named: 'warehouse' target: 'erp.Warehouse'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'deliveries' }.
      PBRelationDescriptor named: 'packages' target: 'erp.Package'
        with: { 'cardinality' -> 'one-to-1..20'. 'inverse' -> 'delivery' } }.

"erp_sales.py:240-246 (class Package(DBObject)): weight is in kilograms."
PBExtension subclass: #ErpSalesPackage.
ErpSalesPackage class >> typeName ^ 'erp.Package'.
ErpSalesPackage class >> entity
  ^ { 'meaning' -> 'One parcel of a delivery'. 'label' -> 'Package' }.
ErpSalesPackage class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Number' }.
      PBFieldDescriptor named: 'weight' type: 'decimal' with: { 'required' -> true. 'unit' -> 'mass:kg' }.
      PBRelationDescriptor named: 'delivery' target: 'erp.Delivery'
        with: { 'cardinality' -> '1..20-to-one'. 'inverse' -> 'packages' } }.
