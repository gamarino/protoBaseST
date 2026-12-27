"-- modules/erp_model.st: the registry module erp_model --

proto_db v2.0.0rc6 examples/tutorial/erp_model.py, in the Smalltalk module spelling (S1) and its declaration
spelling (S1-D; decisions P2-1, P2-11): the tutorials' ERP declared with the semantic model, six types (users,
groups, memberships, persons, opportunities and quotes). Chapter 3 of proto_db's complete tutorial introduces it.
Each extension class is one Python class of the module, in its order; its comment cites the lines it ports.

  ErpModelModule        the module erp_model (erp_model.py:18), no dependencies
  ErpModelGroup         erp.Group (:21-27)
  ErpModelUser          erp.User (:30-40)
  ErpModelMembership    erp.Membership, a relationship type (:43-48)
  ErpModelPerson        erp.Person (:51-58)
  ErpModelOpportunity   erp.Opportunity, with one invariant and one intent (:61-86)
  ErpModelQuote         erp.Quote, a relationship type (:89-94)

The intent move_to follows S1's argument rule (one parameter: [:this :stage | ...]); through a view it is refused
as proto_db refuses a call off a semantic session; that refusal's text equals proto_db's
(tests/conformance/rc6_method_answers.st). Run in a semantic session over a transaction (phase 5, Task 11), its first
argument is the PBIntentContext of the running intent (G8), and it answers the record with its stage changed
(this with: {...}), as
proto_db's self.with_(stage=stage), which updates the opportunity. Computed and Aggregate descriptors keep their expression texts; computing them is phase 3 (P2-15)."

Import from: 'protobase'.

PBModule subclass: #ErpModelModule.
ErpModelModule class >> moduleName  ^ 'erp_model'.
ErpModelModule class >> depends     ^ #().
ErpModelModule class >> extensions
  ^ { ErpModelGroup. ErpModelUser. ErpModelMembership. ErpModelPerson. ErpModelOpportunity. ErpModelQuote }.

"erp_model.py:21-27 (class Group(DBObject))."
PBExtension subclass: #ErpModelGroup.
ErpModelGroup class >> typeName ^ 'erp.Group'.
ErpModelGroup class >> entity
  ^ { 'meaning' -> 'A group of users that share permissions'. 'label' -> 'Group'. 'key' -> #('name') }.
ErpModelGroup class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true. 'label' -> 'Name' }.
      PBRelationToDescriptor named: 'memberships' target: 'erp.Membership' with: { 'role' -> 'group' } }.

"erp_model.py:30-40 (class User(DBObject))."
PBExtension subclass: #ErpModelUser.
ErpModelUser class >> typeName ^ 'erp.User'.
ErpModelUser class >> entity
  ^ { 'meaning' -> 'A person who signs in to the ERP and owns opportunities'. 'label' -> 'User'. 'key' -> #('login') }.
ErpModelUser class >> descriptors
  ^ { PBFieldDescriptor named: 'login' type: 'str' with: { 'required' -> true. 'label' -> 'Login' }.
      PBFieldDescriptor named: 'name' type: 'str'
        with: { 'required' -> true. 'label' -> 'Name'. 'sensitivity' -> 'personal' }.
      PBRelationToDescriptor named: 'memberships' target: 'erp.Membership' with: { 'role' -> 'user' }.
      PBRelationDescriptor named: 'opportunities' target: 'erp.Opportunity'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'owner' }.
      PBAggregateDescriptor named: 'pipeline'
        with: { 'over' -> 'opportunities'. 'where' -> 'stage != ''lost'''. 'sum' -> 'amount'. 'maintained' -> true.
                'meaning' -> 'The total amount of the user''s opportunities that are not lost' } }.

"erp_model.py:43-48 (class Membership(Relationship))."
PBRelationship subclass: #ErpModelMembership.
ErpModelMembership class >> typeName ^ 'erp.Membership'.
ErpModelMembership class >> entity
  ^ { 'meaning' -> 'A user belongs to a group, in a role' }.
ErpModelMembership class >> descriptors
  ^ { PBRoleDescriptor named: 'user' target: 'erp.User' with: { 'inverse' -> 'memberships' }.
      PBRoleDescriptor named: 'group' target: 'erp.Group' with: { 'inverse' -> 'memberships' }.
      PBFieldDescriptor named: 'role' type: (PBEnum values: #('member' 'manager'))
        with: { 'default' -> 'member'. 'meaning' -> 'What the user may do in the group' } }.

"erp_model.py:51-58 (class Person(DBObject))."
PBExtension subclass: #ErpModelPerson.
ErpModelPerson class >> typeName ^ 'erp.Person'.
ErpModelPerson class >> entity
  ^ { 'meaning' -> 'A contact at a customer company'. 'label' -> 'Person' }.
ErpModelPerson class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'
        with: { 'required' -> true. 'label' -> 'Name'. 'sensitivity' -> 'personal' }.
      PBFieldDescriptor named: 'company' type: 'str' with: { 'label' -> 'Company' }.
      PBRelationDescriptor named: 'opportunities' target: 'erp.Opportunity'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'contact' }.
      PBRelationToDescriptor named: 'quotes' target: 'erp.Quote' with: { 'role' -> 'recipient' } }.

"erp_model.py:61-86 (class Opportunity(DBObject)): the descriptors and the intent move_to (:83-86) in the class
 body's order, then the invariant of __constraints__ (:77-81)."
PBExtension subclass: #ErpModelOpportunity.
ErpModelOpportunity class >> typeName ^ 'erp.Opportunity'.
ErpModelOpportunity class >> entity
  ^ { 'meaning' -> 'A possible sale to a customer, owned by a user, moving through stages'. 'label' -> 'Opportunity'.
      'synonyms' -> #('deal') }.
ErpModelOpportunity class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int' with: { 'required' -> true. 'label' -> 'Number' }.
      PBFieldDescriptor named: 'title' type: 'str' with: { 'required' -> true. 'label' -> 'Title' }.
      PBFieldDescriptor named: 'stage' type: (PBEnum values: #('lead' 'qualified' 'proposal' 'won' 'lost'))
        with: { 'default' -> 'lead'. 'label' -> 'Stage' }.
      PBFieldDescriptor named: 'amount' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:company'. 'meaning' -> 'The amount of the sale if it is won' }.
      PBFieldDescriptor named: 'probability' type: 'decimal'
        with: { 'default' -> (Decimal fromString: '0.1'). 'meaning' -> 'The chance of winning, from 0 to 1' }.
      PBComputedDescriptor named: 'expected' expression: 'amount * probability'
        with: { 'unit' -> 'currency:company'. 'meaning' -> 'The amount weighted by the chance of winning' }.
      PBRelationDescriptor named: 'owner' target: 'erp.User'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'opportunities' }.
      PBRelationDescriptor named: 'contact' target: 'erp.Person'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'opportunities' }.
      PBRelationToDescriptor named: 'quotes' target: 'erp.Quote' with: { 'role' -> 'opportunity'. 'ordered' -> true }.
      PBIntent named: 'move_to'
        with: { 'meaning' -> 'Move the opportunity to another stage; a won or lost opportunity is closed'.
                'requires' -> 'stage != ''won'' and stage != ''lost'''. 'parameters' -> { 'stage' -> 'str' } }
        do: [:this :stage | this with: { 'stage' -> stage }].
      PBInvariant expression: 'probability >= 0 and probability <= 1'
        with: { 'name' -> 'probability_range'. 'meaning' -> 'A probability is between 0 and 1'.
                'message' -> 'The probability {probability} is not between 0 and 1' } }.

"erp_model.py:89-94 (class Quote(Relationship))."
PBRelationship subclass: #ErpModelQuote.
ErpModelQuote class >> typeName ^ 'erp.Quote'.
ErpModelQuote class >> entity
  ^ { 'meaning' -> 'An offer sent to a contact for an opportunity, with the terms of that moment' }.
ErpModelQuote class >> descriptors
  ^ { PBRoleDescriptor named: 'opportunity' target: 'erp.Opportunity'
        with: { 'inverse' -> 'quotes'. 'ordered' -> true }.
      PBRoleDescriptor named: 'recipient' target: 'erp.Person' with: { 'inverse' -> 'quotes'. 'binding' -> 'version' }.
      PBFieldDescriptor named: 'amount' type: 'decimal'
        with: { 'required' -> true. 'unit' -> 'currency:company'. 'meaning' -> 'The amount offered in this quote' } }.
