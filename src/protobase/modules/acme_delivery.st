"-- modules/acme_delivery.st: the registry module acme_delivery --

proto_db v2.0.0rc6 docs/kit/semantic/acme_delivery.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): the semantic demo's delivery module. It depends on acme_sales, adds the
delivery date to the order and redefines the label of the order number. proto_db imports it as
docs.kit.semantic.acme_delivery through a runtime's modules_mapping; here the module is this file's class.

  AcmeDeliveryModule   the module acme_delivery (acme_delivery.py:10), depends on acme_sales
  AcmeDeliveryOrder    its extension of acme.sales.Order (:13-16, class OrderDelivery(Extension))

It defines no method: nothing here builds a text answer."

Import from: 'protobase/modules/acme_sales'.

PBModule subclass: #AcmeDeliveryModule.
AcmeDeliveryModule class >> moduleName  ^ 'acme_delivery'.
AcmeDeliveryModule class >> depends     ^ #('acme_sales').
AcmeDeliveryModule class >> extensions  ^ { AcmeDeliveryOrder }.

"acme_delivery.py:13-16 (class OrderDelivery(Extension)): number redefines the presentation of acme_sales' field."
PBExtension subclass: #AcmeDeliveryOrder.
AcmeDeliveryOrder class >> extends ^ 'acme.sales.Order'.
AcmeDeliveryOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'delivery_date' type: 'date' with: { 'meaning' -> 'The committed delivery date' }.
      PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Order no.' } }.
