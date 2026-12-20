"-- modules/erp_unknown.st: the registry module erp_unknown --

proto_db v2.0.0rc6 examples/tutorial/erp_unknown.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): an opportunity's expected close date, which may be unknown or known not to
exist. Chapter 10 of proto_db's semantic model tutorial installs it. Its one field opts in to the value kinds
UNKNOWN and NO_VALUE (unknown_allowed, decision D83).

  ErpUnknownModule        the module erp_unknown (erp_unknown.py:11), depends on erp_model
  ErpUnknownOpportunity   its extension of erp.Opportunity (:14-17, class OpportunityClose(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpUnknownModule.
ErpUnknownModule class >> moduleName  ^ 'erp_unknown'.
ErpUnknownModule class >> depends     ^ #('erp_model').
ErpUnknownModule class >> extensions  ^ { ErpUnknownOpportunity }.

"erp_unknown.py:14-17 (class OpportunityClose(Extension))."
PBExtension subclass: #ErpUnknownOpportunity.
ErpUnknownOpportunity class >> extends ^ 'erp.Opportunity'.
ErpUnknownOpportunity class >> descriptors
  ^ { PBFieldDescriptor named: 'expected_close' type: 'str'
        with: { 'unknown_allowed' -> true.
                'meaning' -> 'When the customer expects to close the deal, as an ISO date' } }.
