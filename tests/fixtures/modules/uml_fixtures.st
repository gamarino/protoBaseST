"-- tests/fixtures/modules/uml_fixtures.st: proto_db's ER/UML and lifecycle fixture modules of the install tests --

proto_db v2.0.0rc6 tests/unit/semantic_modules/acme_uml.py (the modules acme_uml, acme_uml_bound,
acme_uml_required and acme_uml_counted) and acme_lifecycle.py (acme_lc and acme_lc_key), in the Smalltalk module spelling (S1, decision
P2-1): the install rows of test_semantic_uml.py that phase 5, Task 8 ports (fix round 1). The other modules of those
files are Task 16's (the ones it writes over are added here). A test fixture, not shipped.

  acme_uml          acme.uml.Vehicle, its disjoint subtypes Car and Truck and abstract subtype Concept; Shape,
                    complete over Circle and Square; Team, whose members end holds 2 to 5 Players; Wheel; Ticket,
                    with the enforced enumeration acme.uml.Priority and the operational acme.uml.Tag
  acme_uml_bound    adds to acme.uml.Vehicle the end wheels of cardinality 2..*
  acme_uml_required adds to acme.uml.Wheel the required field maker (phase 5, Task 9)
  acme_uml_positive adds to acme.uml.Wheel the structural invariant size_positive (size > 0; phase 5, Task 11)
  acme_uml_positive_audited
                    the same invariant at the level audited, installed over any data, then promoted (Task 15)
  acme_uml_rated    adds to acme.uml.Wheel the field rating (default 3) and the invariant rating >= 1 (Task 11)
  acme_uml_counted  adds to acme.uml.Team the maintained count roster and the structural invariant roster >= 2
  acme_uml_counted_audited
                    the same aggregate and invariant at the level audited, enforced false (Task 16)
  acme_uml_one      adds to acme.uml.Player the end spare of cardinality one (Task 16)
  acme_uml_named    adds to acme.uml.Vehicle the structural invariant named (name != ''; Task 16)
  acme_lc           acme.lc.Fruit, Item (a relationship without a key), Slot (keyed by basket and position),
                    Basket, Door (a lifecycle and the intent force_open), Gate
  acme_lc_key       gives the stored relationship acme.lc.Item the key (basket, fruit)
  acme_lc_key_again restates that key (depends on acme_lc_key; Task 16)
  acme_lc_flow      gives the stored field acme.lc.Gate.state the lifecycle open -> shut (Task 16)"

Import from: 'protobase'.

"=== acme_uml.py ==="
PBModule subclass: #AcmeUmlModule.
AcmeUmlModule class >> moduleName ^ 'acme_uml'.
AcmeUmlModule class >> depends ^ #().
AcmeUmlModule class >> extensions
  ^ { AcmeUmlVehicle. AcmeUmlCar. AcmeUmlTruck. AcmeUmlConcept. AcmeUmlShape. AcmeUmlCircle. AcmeUmlSquare.
      AcmeUmlTeam. AcmeUmlPlayer. AcmeUmlWheel. AcmeUmlTicket }.

PBExtension subclass: #AcmeUmlVehicle.
AcmeUmlVehicle class >> typeName ^ 'acme.uml.Vehicle'.
AcmeUmlVehicle class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.
PBExtension subclass: #AcmeUmlCar.
AcmeUmlCar class >> typeName ^ 'acme.uml.Car'.
AcmeUmlCar class >> supertypes ^ #('acme.uml.Vehicle').
AcmeUmlCar class >> entity ^ { 'disjoint_with' -> #('acme.uml.Truck') }.
AcmeUmlCar class >> descriptors ^ { PBFieldDescriptor named: 'seats' type: 'int' }.
PBExtension subclass: #AcmeUmlTruck.
AcmeUmlTruck class >> typeName ^ 'acme.uml.Truck'.
AcmeUmlTruck class >> supertypes ^ #('acme.uml.Vehicle').
PBExtension subclass: #AcmeUmlConcept.
AcmeUmlConcept class >> typeName ^ 'acme.uml.Concept'.
AcmeUmlConcept class >> supertypes ^ #('acme.uml.Vehicle').
AcmeUmlConcept class >> entity ^ { 'abstract' -> true }.
PBExtension subclass: #AcmeUmlShape.
AcmeUmlShape class >> typeName ^ 'acme.uml.Shape'.
AcmeUmlShape class >> entity ^ { 'complete' -> true }.
AcmeUmlShape class >> descriptors ^ { PBFieldDescriptor named: 'label' type: 'str' }.
PBExtension subclass: #AcmeUmlCircle.
AcmeUmlCircle class >> typeName ^ 'acme.uml.Circle'.
AcmeUmlCircle class >> supertypes ^ #('acme.uml.Shape').
PBExtension subclass: #AcmeUmlSquare.
AcmeUmlSquare class >> typeName ^ 'acme.uml.Square'.
AcmeUmlSquare class >> supertypes ^ #('acme.uml.Shape').
PBExtension subclass: #AcmeUmlTeam.
AcmeUmlTeam class >> typeName ^ 'acme.uml.Team'.
AcmeUmlTeam class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBRelationDescriptor named: 'members' target: 'acme.uml.Player'
        with: { 'cardinality' -> '0..1-to-2..5'. 'inverse' -> 'team' } }.
PBExtension subclass: #AcmeUmlPlayer.
AcmeUmlPlayer class >> typeName ^ 'acme.uml.Player'.
AcmeUmlPlayer class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.
PBExtension subclass: #AcmeUmlWheel.
AcmeUmlWheel class >> typeName ^ 'acme.uml.Wheel'.
AcmeUmlWheel class >> descriptors ^ { PBFieldDescriptor named: 'size' type: 'int' }.
PBExtension subclass: #AcmeUmlTicket.
AcmeUmlTicket class >> typeName ^ 'acme.uml.Ticket'.
Object subclass: #AcmeUmlEnumerations.
"PRIORITY of acme_uml.py: one enumeration, two fields (a class method of an extension would be a definition)."
AcmeUmlEnumerations class >> priority
  ^ PBEnum values: #('low' 'high')
    with: { 'name' -> 'acme.uml.Priority'. 'enforced' -> true. 'meaning' -> 'How soon a ticket is handled' }.
AcmeUmlTicket class >> descriptors
  ^ { PBFieldDescriptor named: 'priority' type: AcmeUmlEnumerations priority with: { 'default' -> 'low' }.
      PBFieldDescriptor named: 'escalation' type: AcmeUmlEnumerations priority.
      PBFieldDescriptor named: 'tag' type: (PBEnum values: #('red' 'blue') with: { 'name' -> 'acme.uml.Tag' }).
      PBFieldDescriptor named: 'note' type: 'str' }.

PBModule subclass: #AcmeUmlBoundModule.
AcmeUmlBoundModule class >> moduleName ^ 'acme_uml_bound'.
AcmeUmlBoundModule class >> depends ^ #('acme_uml').
AcmeUmlBoundModule class >> extensions ^ { AcmeUmlVehicleWheels }.
PBExtension subclass: #AcmeUmlVehicleWheels.
AcmeUmlVehicleWheels class >> extends ^ 'acme.uml.Vehicle'.
AcmeUmlVehicleWheels class >> descriptors
  ^ { PBRelationDescriptor named: 'wheels' target: 'acme.uml.Wheel' with: { 'cardinality' -> '2..*' } }.

PBModule subclass: #AcmeUmlRequiredModule.
AcmeUmlRequiredModule class >> moduleName ^ 'acme_uml_required'.
AcmeUmlRequiredModule class >> depends ^ #('acme_uml').
AcmeUmlRequiredModule class >> extensions ^ { AcmeUmlWheelMaker }.
PBExtension subclass: #AcmeUmlWheelMaker.
AcmeUmlWheelMaker class >> extends ^ 'acme.uml.Wheel'.
AcmeUmlWheelMaker class >> descriptors
  ^ { PBFieldDescriptor named: 'maker' type: 'str' with: { 'required' -> true } }.

PBModule subclass: #AcmeUmlCountedModule.
AcmeUmlCountedModule class >> moduleName ^ 'acme_uml_counted'.
AcmeUmlCountedModule class >> depends ^ #('acme_uml').
AcmeUmlCountedModule class >> extensions ^ { AcmeUmlTeamCounted }.
PBExtension subclass: #AcmeUmlTeamCounted.
AcmeUmlTeamCounted class >> extends ^ 'acme.uml.Team'.
AcmeUmlTeamCounted class >> descriptors
  ^ { PBAggregateDescriptor named: 'roster' with: { 'over' -> 'members'. 'count' -> true. 'maintained' -> true }.
      PBInvariant expression: 'roster >= 2' with: { 'name' -> 'staffed'. 'meaning' -> 'A team has at least two players' } }.

"acme_uml_positive and acme_uml_rated (acme_uml.py WheelPositive, WheelRated; phase 5, Task 11): structural invariants
 an install adds to the stored type acme.uml.Wheel, whose stored entities the install audits."
PBModule subclass: #AcmeUmlPositiveModule.
AcmeUmlPositiveModule class >> moduleName ^ 'acme_uml_positive'.
AcmeUmlPositiveModule class >> depends ^ #('acme_uml').
AcmeUmlPositiveModule class >> extensions ^ { AcmeUmlWheelPositive }.
PBExtension subclass: #AcmeUmlWheelPositive.
AcmeUmlWheelPositive class >> extends ^ 'acme.uml.Wheel'.
AcmeUmlWheelPositive class >> descriptors
  ^ { PBInvariant expression: 'size > 0' with: { 'name' -> 'size_positive'. 'meaning' -> 'A wheel has a positive size' } }.

"acme_uml_positive_audited (acme_uml.py WheelPositiveAudited; phase 5, Task 15): the same rule at the level audited
 (operational: installed over any data, then promoted)."
PBModule subclass: #AcmeUmlPositiveAuditedModule.
AcmeUmlPositiveAuditedModule class >> moduleName ^ 'acme_uml_positive_audited'.
AcmeUmlPositiveAuditedModule class >> depends ^ #('acme_uml').
AcmeUmlPositiveAuditedModule class >> extensions ^ { AcmeUmlWheelPositiveAudited }.
PBExtension subclass: #AcmeUmlWheelPositiveAudited.
AcmeUmlWheelPositiveAudited class >> extends ^ 'acme.uml.Wheel'.
AcmeUmlWheelPositiveAudited class >> descriptors
  ^ { PBInvariant expression: 'size > 0' with: { 'name' -> 'size_positive'. 'meaning' -> 'A wheel has a positive size'.
      'enforced' -> false. 'level' -> 'audited' } }.

PBModule subclass: #AcmeUmlRatedModule.
AcmeUmlRatedModule class >> moduleName ^ 'acme_uml_rated'.
AcmeUmlRatedModule class >> depends ^ #('acme_uml').
AcmeUmlRatedModule class >> extensions ^ { AcmeUmlWheelRated }.
PBExtension subclass: #AcmeUmlWheelRated.
AcmeUmlWheelRated class >> extends ^ 'acme.uml.Wheel'.
AcmeUmlWheelRated class >> descriptors
  ^ { PBFieldDescriptor named: 'rating' type: 'int' with: { 'default' -> 3 }.
      PBInvariant expression: 'rating >= 1' with: { 'name' -> 'rated'. 'meaning' -> 'A wheel is rated at least 1' } }.

"=== acme_lifecycle.py ==="
PBModule subclass: #AcmeLcModule.
AcmeLcModule class >> moduleName ^ 'acme_lc'.
AcmeLcModule class >> depends ^ #().
AcmeLcModule class >> extensions ^ { AcmeLcFruit. AcmeLcItem. AcmeLcSlot. AcmeLcBasket. AcmeLcDoor. AcmeLcGate }.

PBExtension subclass: #AcmeLcFruit.
AcmeLcFruit class >> typeName ^ 'acme.lc.Fruit'.
AcmeLcFruit class >> entity ^ { 'key' -> #('name') }.
AcmeLcFruit class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.
PBRelationship subclass: #AcmeLcItem.
AcmeLcItem class >> typeName ^ 'acme.lc.Item'.
AcmeLcItem class >> descriptors
  ^ { PBRoleDescriptor named: 'basket' target: 'acme.lc.Basket' with: { 'inverse' -> 'items' }.
      PBRoleDescriptor named: 'fruit' target: 'acme.lc.Fruit'.
      PBFieldDescriptor named: 'grade' type: 'str' }.
PBRelationship subclass: #AcmeLcSlot.
AcmeLcSlot class >> typeName ^ 'acme.lc.Slot'.
AcmeLcSlot class >> entity ^ { 'key' -> #('basket' 'position') }.
AcmeLcSlot class >> descriptors
  ^ { PBRoleDescriptor named: 'basket' target: 'acme.lc.Basket' with: { 'inverse' -> 'slots' }.
      PBRoleDescriptor named: 'fruit' target: 'acme.lc.Fruit'.
      PBFieldDescriptor named: 'position' type: 'int' }.
PBExtension subclass: #AcmeLcBasket.
AcmeLcBasket class >> typeName ^ 'acme.lc.Basket'.
AcmeLcBasket class >> entity ^ { 'key' -> #('label') }.
AcmeLcBasket class >> descriptors
  ^ { PBFieldDescriptor named: 'label' type: 'str'.
      PBRelationToDescriptor named: 'items' target: 'acme.lc.Item' with: { 'role' -> 'basket' }.
      PBRelationToDescriptor named: 'slots' target: 'acme.lc.Slot' with: { 'role' -> 'basket' } }.
PBExtension subclass: #AcmeLcDoor.
AcmeLcDoor class >> typeName ^ 'acme.lc.Door'.
AcmeLcDoor class >> descriptors
  ^ { PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'closed' 'locked'))
        with: { 'default' -> 'open'.
                'transitions' -> { 'open' -> #('closed'). 'closed' -> #('open' 'locked'). 'locked' -> #('closed') } }.
      PBIntent named: 'force_open' with: { 'meaning' -> 'Open the door, whatever its state' }
        do: [:this | this record with: 'state' value: 'open'] }.
PBExtension subclass: #AcmeLcGate.
AcmeLcGate class >> typeName ^ 'acme.lc.Gate'.
AcmeLcGate class >> descriptors ^ { PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'shut')) }.

PBModule subclass: #AcmeLcKeyModule.
AcmeLcKeyModule class >> moduleName ^ 'acme_lc_key'.
AcmeLcKeyModule class >> depends ^ #('acme_lc').
AcmeLcKeyModule class >> extensions ^ { AcmeLcItemKey }.
PBExtension subclass: #AcmeLcItemKey.
AcmeLcItemKey class >> extends ^ 'acme.lc.Item'.
AcmeLcItemKey class >> entity ^ { 'key' -> #('basket' 'fruit') }.

"=== the modules of the ER/UML write rows (phase 5, Task 16) ==="

"acme_uml.py TeamCountedAudited: acme_uml_counted's aggregate and invariant, the invariant enforced false at the level
 audited (installed over any data, then promoted)."
PBModule subclass: #AcmeUmlCountedAuditedModule.
AcmeUmlCountedAuditedModule class >> moduleName ^ 'acme_uml_counted_audited'.
AcmeUmlCountedAuditedModule class >> depends ^ #('acme_uml').
AcmeUmlCountedAuditedModule class >> extensions ^ { AcmeUmlTeamCountedAudited }.
PBExtension subclass: #AcmeUmlTeamCountedAudited.
AcmeUmlTeamCountedAudited class >> extends ^ 'acme.uml.Team'.
AcmeUmlTeamCountedAudited class >> descriptors
  ^ { PBAggregateDescriptor named: 'roster' with: { 'over' -> 'members'. 'count' -> true. 'maintained' -> true }.
      PBInvariant expression: 'roster >= 2' with: { 'name' -> 'staffed'. 'meaning' -> 'A team has at least two players'.
        'enforced' -> false. 'level' -> 'audited' } }.

"acme_uml.py PlayerSpare: an end of cardinality one."
PBModule subclass: #AcmeUmlOneModule.
AcmeUmlOneModule class >> moduleName ^ 'acme_uml_one'.
AcmeUmlOneModule class >> depends ^ #('acme_uml').
AcmeUmlOneModule class >> extensions ^ { AcmeUmlPlayerSpare }.
PBExtension subclass: #AcmeUmlPlayerSpare.
AcmeUmlPlayerSpare class >> extends ^ 'acme.uml.Player'.
AcmeUmlPlayerSpare class >> descriptors
  ^ { PBRelationDescriptor named: 'spare' target: 'acme.uml.Wheel' with: { 'cardinality' -> 'one' } }.

"acme_uml.py VehicleNamed: a structural invariant on the supertype, audited over its subtypes' entities."
PBModule subclass: #AcmeUmlNamedModule.
AcmeUmlNamedModule class >> moduleName ^ 'acme_uml_named'.
AcmeUmlNamedModule class >> depends ^ #('acme_uml').
AcmeUmlNamedModule class >> extensions ^ { AcmeUmlVehicleNamed }.
PBExtension subclass: #AcmeUmlVehicleNamed.
AcmeUmlVehicleNamed class >> extends ^ 'acme.uml.Vehicle'.
AcmeUmlVehicleNamed class >> descriptors
  ^ { PBInvariant expression: 'name != ''''' with: { 'name' -> 'named'. 'meaning' -> 'A vehicle has a name' } }.

"acme_lifecycle.py ItemKeyAgain: the key of acme_lc_key restated by a later module."
PBModule subclass: #AcmeLcKeyAgainModule.
AcmeLcKeyAgainModule class >> moduleName ^ 'acme_lc_key_again'.
AcmeLcKeyAgainModule class >> depends ^ #('acme_lc_key').
AcmeLcKeyAgainModule class >> extensions ^ { AcmeLcItemKeyAgain }.
PBExtension subclass: #AcmeLcItemKeyAgain.
AcmeLcItemKeyAgain class >> extends ^ 'acme.lc.Item'.
AcmeLcItemKeyAgain class >> entity ^ { 'key' -> #('basket' 'fruit') }.

"acme_lifecycle.py GateFlow: the stored field acme.lc.Gate.state given a lifecycle."
PBModule subclass: #AcmeLcFlowModule.
AcmeLcFlowModule class >> moduleName ^ 'acme_lc_flow'.
AcmeLcFlowModule class >> depends ^ #('acme_lc').
AcmeLcFlowModule class >> extensions ^ { AcmeLcGateFlow }.
PBExtension subclass: #AcmeLcGateFlow.
AcmeLcGateFlow class >> extends ^ 'acme.lc.Gate'.
AcmeLcGateFlow class >> descriptors
  ^ { PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'shut'))
        with: { 'transitions' -> { 'open' -> #('shut') } } }.
