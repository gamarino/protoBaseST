"-- modules/erp_regions_required.st: the registry module erp_regions_required --

proto_db v2.0.0rc6 examples/tutorial/erp_regions_required.py, in the Smalltalk module spelling (S1) and its
declaration spelling (S1-D; decisions P2-1, P2-11): the region of erp_regions declared required from the start.
Chapter 6 of proto_db's semantic model tutorial tries to install it into a database whose opportunities have no
region, and the install's audit refuses it (decision D84; installing is phase 5).

  ErpRegionsRequiredModule        the module erp_regions_required (erp_regions_required.py:10), depends on erp_model
  ErpRegionsRequiredOpportunity   its extension of erp.Opportunity (:13-15, class OpportunityRegionRequired(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpRegionsRequiredModule.
ErpRegionsRequiredModule class >> moduleName  ^ 'erp_regions_required'.
ErpRegionsRequiredModule class >> depends     ^ #('erp_model').
ErpRegionsRequiredModule class >> extensions  ^ { ErpRegionsRequiredOpportunity }.

"erp_regions_required.py:13-15 (class OpportunityRegionRequired(Extension))."
PBExtension subclass: #ErpRegionsRequiredOpportunity.
ErpRegionsRequiredOpportunity class >> extends ^ 'erp.Opportunity'.
ErpRegionsRequiredOpportunity class >> descriptors
  ^ { PBFieldDescriptor named: 'region' type: 'str'
        with: { 'required' -> true. 'label' -> 'Region'. 'meaning' -> 'The sales region the opportunity belongs to' } }.
