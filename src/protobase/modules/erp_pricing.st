"-- modules/erp_pricing.st: the registry module erp_pricing --

proto_db v2.0.0rc6 examples/tutorial/erp_pricing.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): relationship identity, valid time and lineage (decisions D108, D109, D111).
Page 13a of proto_db's semantic model tutorial installs it.

  ErpPricingModule           the module erp_pricing (erp_pricing.py:23), depends on erp_model and erp_sales
  ErpPricingPriceAgreement   erp.PriceAgreement (:26-36): an identified relationship with a valid-time period
                             (valid_from, required, and valid_to, open when absent); its key holds per period
  ErpPricingPriceQuote       erp.PriceQuote (:39-46): a relationship whose roles target another relationship;
                             agreement is bound by identity, current by lineage"

Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.

PBModule subclass: #ErpPricingModule.
ErpPricingModule class >> moduleName  ^ 'erp_pricing'.
ErpPricingModule class >> depends     ^ #('erp_model' 'erp_sales').
ErpPricingModule class >> extensions  ^ { ErpPricingPriceAgreement. ErpPricingPriceQuote }.

"erp_pricing.py:26-36 (class PriceAgreement(Relationship))."
PBRelationship subclass: #ErpPricingPriceAgreement.
ErpPricingPriceAgreement class >> typeName ^ 'erp.PriceAgreement'.
ErpPricingPriceAgreement class >> entity
  ^ { 'meaning' -> 'The price of a product in a price list during a period'. 'label' -> 'Price agreement'.
      'identified' -> true. 'key' -> #('price_list' 'product').
      'validity' -> (PBValidity start: 'valid_from' end: 'valid_to' kind: 'date') }.
ErpPricingPriceAgreement class >> descriptors
  ^ { PBRoleDescriptor named: 'price_list' target: 'erp.PriceList' with: { 'inverse' -> 'agreements' }.
      PBRoleDescriptor named: 'product' target: 'erp.Product' with: { 'inverse' -> 'agreements' }.
      PBFieldDescriptor named: 'price' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:price_list'.
                'meaning' -> 'The price of the product in the list while the agreement is valid' } }.

"erp_pricing.py:39-46 (class PriceQuote(Relationship))."
PBRelationship subclass: #ErpPricingPriceQuote.
ErpPricingPriceQuote class >> typeName ^ 'erp.PriceQuote'.
ErpPricingPriceQuote class >> entity
  ^ { 'meaning' -> 'A quantity of a product quoted to an opportunity at a price agreement' }.
ErpPricingPriceQuote class >> descriptors
  ^ { PBRoleDescriptor named: 'opportunity' target: 'erp.Opportunity' with: { 'inverse' -> 'price_quotes' }.
      PBRoleDescriptor named: 'agreement' target: 'erp.PriceAgreement' with: { 'inverse' -> 'price_quotes' }.
      PBRoleDescriptor named: 'current' target: 'erp.PriceAgreement'
        with: { 'binding' -> 'lineage'.
                'meaning' -> 'The agreement in force at the date read, in the lineage of the agreement quoted' }.
      PBFieldDescriptor named: 'quantity' type: 'decimal'
        with: { 'required' -> true. 'meaning' -> 'The quantity quoted' } }.
