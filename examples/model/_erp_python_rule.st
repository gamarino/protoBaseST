"-- examples/model/_erp_python_rule.st: the registry module erp_python_rule --

The Smalltalk version of examples/model/erp_python_rule.py, the module of chapter M4's edge example (the
database examples/model/build_python_rule.py writes): an extension of erp.Opportunity whose computed attribute
python_expected is a Python function. proto_db catalogues a function as Python-only (R276: languages
['python'], no expression), so this version declares the attribute as defined in Python with
PBComputedDescriptor named:languages:with: (spelling S3-P, decision P3-11), whose catalog item is proto_db's, and
protoBaseST refuses to evaluate it (decision P3-4). tests/interop/rc6_corpus_modules.tsv lists this file as the
module's Smalltalk version, so the corpus scripts compare its module item, resolution and dumps with rc6's.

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
