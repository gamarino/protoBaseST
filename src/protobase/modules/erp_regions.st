"-- modules/erp_regions.st: the registry module erp_regions --

proto_db v2.0.0rc6 examples/tutorial/erp_regions.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): a schema change installed into a database that already has entities.
Chapter 6 of proto_db's semantic model tutorial installs it. It adds an optional field to the opportunity and a
maintained aggregate to the user. The region is optional on purpose: an install that declared it required over
stored opportunities without one would be refused by its audit (decision D84; erp_regions_required is that module).

  ErpRegionsModule        the module erp_regions (erp_regions.py:13), depends on erp_model
  ErpRegionsOpportunity   its extension of erp.Opportunity (:16-18, class OpportunityRegion(Extension))
  ErpRegionsUser          its extension of erp.User (:21-24, class UserWon(Extension))"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpRegionsModule.
ErpRegionsModule class >> moduleName  ^ 'erp_regions'.
ErpRegionsModule class >> depends     ^ #('erp_model').
ErpRegionsModule class >> extensions  ^ { ErpRegionsOpportunity. ErpRegionsUser }.

"erp_regions.py:16-18 (class OpportunityRegion(Extension))."
PBExtension subclass: #ErpRegionsOpportunity.
ErpRegionsOpportunity class >> extends ^ 'erp.Opportunity'.
ErpRegionsOpportunity class >> descriptors
  ^ { PBFieldDescriptor named: 'region' type: 'str'
        with: { 'label' -> 'Region'. 'meaning' -> 'The sales region the opportunity belongs to' } }.

"erp_regions.py:21-24 (class UserWon(Extension))."
PBExtension subclass: #ErpRegionsUser.
ErpRegionsUser class >> extends ^ 'erp.User'.
ErpRegionsUser class >> descriptors
  ^ { PBAggregateDescriptor named: 'won'
        with: { 'over' -> 'opportunities'. 'where' -> 'stage == ''won'''. 'sum' -> 'amount'. 'maintained' -> true.
                'meaning' -> 'The total amount of the user''s won opportunities' } }.
