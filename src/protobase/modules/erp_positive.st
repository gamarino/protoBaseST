"-- modules/erp_positive.st: the registry module erp_positive --

proto_db v2.0.0rc6 examples/tutorial/erp_positive.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): a structural rule added by a later module to a type that has stored data.
Chapter 4 of proto_db's semantic model tutorial installs it over stored opportunities, and the install is refused
while one violates it (installing is phase 5). erp_positive_warned and erp_rules state the same rule,
positive_amount, at the levels warned and audited: the three modules are alternatives, never composed.

  ErpPositiveModule        the module erp_positive (erp_positive.py:13), depends on erp_model
  ErpPositiveOpportunity   its extension of erp.Opportunity (:16-21, class OpportunityPositive(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpPositiveModule.
ErpPositiveModule class >> moduleName  ^ 'erp_positive'.
ErpPositiveModule class >> depends     ^ #('erp_model').
ErpPositiveModule class >> extensions  ^ { ErpPositiveOpportunity }.

"erp_positive.py:16-21 (class OpportunityPositive(Extension))."
PBExtension subclass: #ErpPositiveOpportunity.
ErpPositiveOpportunity class >> extends ^ 'erp.Opportunity'.
ErpPositiveOpportunity class >> descriptors
  ^ { PBInvariant expression: 'amount > 0'
        with: { 'name' -> 'positive_amount'. 'meaning' -> 'An opportunity has a positive amount'.
                'message' -> 'The amount {amount} is not positive' } }.
