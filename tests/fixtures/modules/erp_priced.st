"-- tests/fixtures/modules/erp_priced.st: the registry module erp_priced, a test fixture --

proto_db v2.0.0rc6 examples/tutorial/semantic/08_one_question_one_tree.py, the module text PRICED the chapter
script declares inside the script (:181-194, chapter docs/tutorial/semantic-model/08-one-question-one-tree.md,
line 370), in the Smalltalk module spelling (S1) and its declaration spelling (S1-D; decisions P2-1, P2-11).

A test fixture, not shipped (gate answer Q4, decision P3-30): no file of src/ imports it. Only the replay harnesses
load it (tests/interop/rc6_semantic_replay.sh puts tests/fixtures/modules on STPATH), so that the rc6 corpus's
database that lists erp_priced is replayed. The loading rule (src/protobase/semstore.st, step 7) checks its Module
item against the one proto_db stored when the chapter installed the module.

  ErpPricedModule        the module erp_priced (:187), depends on erp_model
  ErpPricedOpportunity   its extension of erp.Opportunity (:190-193, class PricedOpportunity(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpPricedModule.
ErpPricedModule class >> moduleName  ^ 'erp_priced'.
ErpPricedModule class >> depends     ^ #('erp_model').
ErpPricedModule class >> extensions  ^ { ErpPricedOpportunity }.

"08_one_question_one_tree.py:190-193 (class PricedOpportunity(Extension))."
PBExtension subclass: #ErpPricedOpportunity.
ErpPricedOpportunity class >> extends ^ 'erp.Opportunity'.
ErpPricedOpportunity class >> descriptors
  ^ { PBFieldDescriptor named: 'currency' type: 'str'
        with: { 'meaning' -> 'The ISO 4217 code of the currency the deal is priced in' }.
      PBFieldDescriptor named: 'price' type: 'decimal'
        with: { 'unit' -> 'currency:currency'. 'meaning' -> 'The price of the sale, in the deal''s currency' } }.
