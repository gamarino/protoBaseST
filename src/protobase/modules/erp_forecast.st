"-- modules/erp_forecast.st: the registry module erp_forecast --

proto_db v2.0.0rc6 examples/tutorial/erp_forecast.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): a later module that extends the semantic ERP of erp_model. Chapter 5 of
proto_db's semantic model tutorial installs it. Without editing erp_model it adds a field to the opportunity,
relabels its title, and declares a subtype of the person, a key contact, which an opportunity accepts as its
contact (Python's class KeyContact(Person): the supertype erp.Person).

  ErpForecastModule        the module erp_forecast (erp_forecast.py:14), depends on erp_model
  ErpForecastOpportunity   its extension of erp.Opportunity (:17-20, class OpportunityForecast(Extension))
  ErpForecastKeyContact    erp.KeyContact, a person (:23-27)"

Import from: 'protobase/modules/erp_model'.

PBModule subclass: #ErpForecastModule.
ErpForecastModule class >> moduleName  ^ 'erp_forecast'.
ErpForecastModule class >> depends     ^ #('erp_model').
ErpForecastModule class >> extensions  ^ { ErpForecastOpportunity. ErpForecastKeyContact }.

"erp_forecast.py:17-20 (class OpportunityForecast(Extension)): title is the same field with a new label."
PBExtension subclass: #ErpForecastOpportunity.
ErpForecastOpportunity class >> extends ^ 'erp.Opportunity'.
ErpForecastOpportunity class >> descriptors
  ^ { PBFieldDescriptor named: 'close_date' type: 'date'
        with: { 'meaning' -> 'The date the sale is expected to close' }.
      PBFieldDescriptor named: 'title' type: 'str' with: { 'required' -> true. 'label' -> 'Subject' } }.

"erp_forecast.py:23-27 (class KeyContact(Person))."
PBExtension subclass: #ErpForecastKeyContact.
ErpForecastKeyContact class >> typeName   ^ 'erp.KeyContact'.
ErpForecastKeyContact class >> supertypes ^ #('erp.Person').
ErpForecastKeyContact class >> entity
  ^ { 'meaning' -> 'A contact at a customer with whom the company agreed a service level'. 'label' -> 'Key contact' }.
ErpForecastKeyContact class >> descriptors
  ^ { PBFieldDescriptor named: 'tier' type: (PBEnum values: #('gold' 'silver'))
        with: { 'default' -> 'silver'. 'meaning' -> 'The service level agreed with the customer' } }.
