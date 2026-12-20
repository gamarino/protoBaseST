"-- modules/erp_crm.st: the registry module erp_crm --

proto_db v2.0.0rc6 examples/tutorial/erp_crm.py, in the Smalltalk module spelling (S1, decision P2-1; the
spelling section's own sample): a later module that refines erp_labels without editing it. Chapter 8 of proto_db's
complete tutorial installs it after erp_labels. Its label calls the definition it overrides through
this inherited (Python's self._super()), and its currency default replaces the earlier one.

  ErpCrmModule        the module erp_crm (erp_crm.py:8), depends on erp_labels
  ErpCrmOpportunity   its extension of erp.Opportunity (:11-16): currency 'USD' and label

The label renders each value as Python's f-string does, with PBCodec pyStr: (decision P2-22). It reads
expected, erp_model's Computed: computing it is phase 3 (P2-15), so until then running label through a view
refuses with PBNotSupportedError where proto_db answers the text (or raises, when amount is missing). Its answers
are not verified against proto_db: phase 3 carries the comparison, once expected is computed."

Import from: 'protobase/modules/erp_labels'.

PBModule subclass: #ErpCrmModule.
ErpCrmModule class >> moduleName  ^ 'erp_crm'.
ErpCrmModule class >> depends     ^ #('erp_labels').
ErpCrmModule class >> extensions  ^ { ErpCrmOpportunity }.

"erp_crm.py:11-16 (@crm.extends('erp.Opportunity') class Opportunity)."
PBExtension subclass: #ErpCrmOpportunity.
ErpCrmOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpCrmOpportunity class >> currency ^ 'USD'.
ErpCrmOpportunity class >> label
  ^ [:this | (PBCodec pyStr: this inherited label) , ', expected ' , (PBCodec pyStr: this expected) , ' '
    , (PBCodec pyStr: this currency)].
