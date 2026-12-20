"-- modules/erp_rules.st: the registry module erp_rules --

proto_db v2.0.0rc6 examples/tutorial/erp_rules.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): operational rules on the semantic ERP of erp_model. Chapter 10 of proto_db's
semantic model tutorial installs it. Its two rules never refuse a commit (decision D77): amount_cap is warned and
positive_amount is audited.

  ErpRulesModule        the module erp_rules (erp_rules.py:11), depends on erp_model
  ErpRulesOpportunity   its extension of erp.Opportunity (:14-21, class OpportunityRules(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpRulesModule.
ErpRulesModule class >> moduleName  ^ 'erp_rules'.
ErpRulesModule class >> depends     ^ #('erp_model').
ErpRulesModule class >> extensions  ^ { ErpRulesOpportunity }.

"erp_rules.py:14-21 (class OpportunityRules(Extension)): the two invariants of __constraints__, in their order."
PBExtension subclass: #ErpRulesOpportunity.
ErpRulesOpportunity class >> extends ^ 'erp.Opportunity'.
ErpRulesOpportunity class >> descriptors
  ^ { PBInvariant expression: 'amount <= 50000'
        with: { 'name' -> 'amount_cap'. 'enforced' -> false. 'level' -> 'warned'.
                'meaning' -> 'A deal above 50000 needs a second approval' }.
      PBInvariant expression: 'amount > 0'
        with: { 'name' -> 'positive_amount'. 'enforced' -> false. 'level' -> 'audited'.
                'meaning' -> 'An opportunity has a positive amount' } }.
