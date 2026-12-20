"-- examples/model/_erp_python_rule.st: the registry module erp_python_rule --

The Smalltalk version of examples/model/erp_python_rule.py, the module of chapter M4's edge example (the
database examples/model/build_python_rule.py writes): an extension of erp.Opportunity whose computed attribute
python_expected is a Python function. proto_db catalogues a function as Python-only (R276: languages
['python'], no expression), so this version declares the attribute as defined in Python, and protoBaseST refuses
to evaluate it (decision P3-4).

PENDING: phase 3, plan Task 7. S1-D has no spelling yet for a computed attribute defined in another language (a
block is refused, P2-21 (e)); PBComputedDescriptor class >> named:languages:with: is the spelling the M4 draft
assumes, and Task 7 decides it. Until then this module cannot be installed or verified, and
tests/interop/rc6_corpus_modules.tsv lists erp_python_rule as 'none'.

  ErpPythonRuleModule        the module erp_python_rule (erp_python_rule.py), depends on erp_model
  ErpPythonRuleOpportunity   its extension of erp.Opportunity (class OpportunityPythonRule(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpPythonRuleModule.
ErpPythonRuleModule class >> moduleName  ^ 'erp_python_rule'.
ErpPythonRuleModule class >> depends     ^ #('erp_model').
ErpPythonRuleModule class >> extensions  ^ { ErpPythonRuleOpportunity }.

"erp_python_rule.py (class OpportunityPythonRule(Extension))."
PBExtension subclass: #ErpPythonRuleOpportunity.
ErpPythonRuleOpportunity class >> extends ^ 'erp.Opportunity'.
ErpPythonRuleOpportunity class >> descriptors
  ^ { PBComputedDescriptor named: 'python_expected' languages: #('python')
        with: { 'unit' -> 'currency:company'.
                'meaning' -> 'The amount weighted by the chance of winning, computed by a Python function' } }.
