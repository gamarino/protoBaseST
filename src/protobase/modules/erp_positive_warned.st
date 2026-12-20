"-- modules/erp_positive_warned.st: the registry module erp_positive_warned --

proto_db v2.0.0rc6 examples/tutorial/erp_positive_warned.py, in the Smalltalk module spelling (S1) and its
declaration spelling (S1-D; decisions P2-1, P2-11): the rule of erp_positive declared operational, at the level
warned. Chapter 4 of proto_db's semantic model tutorial installs it over stored opportunities that violate the rule
(an operational rule reports, it does not refuse), fixes them, then promotes the rule to structural.

  ErpPositiveWarnedModule        the module erp_positive_warned (erp_positive_warned.py:12), depends on erp_model
  ErpPositiveWarnedOpportunity   its extension of erp.Opportunity (:15-20, class OpportunityPositiveWarned(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpPositiveWarnedModule.
ErpPositiveWarnedModule class >> moduleName  ^ 'erp_positive_warned'.
ErpPositiveWarnedModule class >> depends     ^ #('erp_model').
ErpPositiveWarnedModule class >> extensions  ^ { ErpPositiveWarnedOpportunity }.

"erp_positive_warned.py:15-20 (class OpportunityPositiveWarned(Extension))."
PBExtension subclass: #ErpPositiveWarnedOpportunity.
ErpPositiveWarnedOpportunity class >> extends ^ 'erp.Opportunity'.
ErpPositiveWarnedOpportunity class >> descriptors
  ^ { PBInvariant expression: 'amount > 0'
        with: { 'name' -> 'positive_amount'. 'meaning' -> 'An opportunity has a positive amount'.
                'message' -> 'The amount {amount} is not positive'. 'enforced' -> false. 'level' -> 'warned' } }.
