"_erp_export.st: the module erp_export of model chapter M8, as examples/model/08_modules_and_extension_4_install.st
 (lines 31 to 37) and 08_modules_and_extension_1_simple.st (lines 61 to 67) declare it inside the program, copied
 verbatim (model_program_spaces.sh checks the copy). Imported by _st_rc6_semantic_replay.st through
 st_semantic_to_py.sh $ST_EXTRA_MODULES (phase 5 fix wave, final review F6). Never run as a test on its own."
Import from: 'protobase'.
Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpExportModule.
ErpExportModule class >> moduleName  ^ 'erp_export'.
ErpExportModule class >> depends     ^ #('erp_model').
ErpExportModule class >> extensions  ^ { ErpExportOpportunity }.
PBExtension subclass: #ErpExportOpportunity.
ErpExportOpportunity class >> extends  ^ 'erp.Opportunity'.
ErpExportOpportunity class >> currency ^ 'BRL'.
