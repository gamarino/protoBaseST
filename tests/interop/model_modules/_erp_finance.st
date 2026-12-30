"_erp_finance.st: the module erp_finance of model chapter M8, as examples/model/08_modules_and_extension_4_install.st
 (lines 24 to 30) and 08_modules_and_extension_1_simple.st (lines 53 to 59) declare it inside the program, copied
 verbatim (model_program_spaces.sh checks the copy). Imported by _st_rc6_semantic_replay.st through
 st_semantic_to_py.sh $ST_EXTRA_MODULES (phase 5 fix wave, final review F6). Never run as a test on its own."
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpFinanceModule.
ErpFinanceModule class >> moduleName  ^ 'erp_finance'.
ErpFinanceModule class >> depends     ^ #('erp_model').
ErpFinanceModule class >> extensions  ^ { ErpFinanceOpportunity }.
PBExtension subclass: #ErpFinanceOpportunity.
ErpFinanceOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpFinanceOpportunity class >> currency ^ 'EUR'.
