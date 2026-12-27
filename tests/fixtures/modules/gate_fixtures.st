"-- tests/fixtures/modules/gate_fixtures.st: the registry modules of the install-audit rows (phase 5, Task 8 fix round 1) --

The Smalltalk versions of tests/interop/rc6_gate_fixtures.py, declaration for declaration: gate_base, whose data
py_rc6_gate_space.py write-audit stores, and one module per audit branch of proto_db v2.0.0rc6
semantic/migrations.py audit_install over it.

  gate_base           gate.Item (name); gate.Link, an identified relationship (source, target; ends links_out,
                      links_in; weight); gate.Bond, a relationship whose atoms live in the ends (a, b; ends bonds,
                      bonded; code)
  gate_unidentified   makes gate.Link no longer identified (a False rc6 composes as no statement)
  gate_identified     makes gate.Bond identified (_audit_identity, atoms in the ends)
  gate_period         gives gate.Item a period (_audit_periods)
  gate_keyed          gives gate.Bond the key (a, code) (_audit_keys)
  gate_bond_rule      a structural invariant on gate.Bond (_audit_atoms)
  gate_counted        a maintained aggregate on gate.Item and a structural invariant reading it
  gate_lower          an end of gate.Item with a lower bound (the end branch of _added_requirements)
  gate_typed          a value type on the field label of gate.Item (_added_value_types)"

Import from: 'protobase'.

PBModule subclass: #GateBaseModule.
GateBaseModule class >> moduleName ^ 'gate_base'.
GateBaseModule class >> depends ^ #().
GateBaseModule class >> extensions ^ { GateItem. GateLink. GateBond }.

PBExtension subclass: #GateItem.
GateItem class >> typeName ^ 'gate.Item'.
GateItem class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' }.

PBRelationship subclass: #GateLink.
GateLink class >> typeName ^ 'gate.Link'.
GateLink class >> entity ^ { 'identified' -> true }.
GateLink class >> descriptors
  ^ { PBRoleDescriptor named: 'source' target: 'gate.Item' with: { 'inverse' -> 'links_out' }.
      PBRoleDescriptor named: 'target' target: 'gate.Item' with: { 'inverse' -> 'links_in' }.
      PBFieldDescriptor named: 'weight' type: 'int' }.

PBRelationship subclass: #GateBond.
GateBond class >> typeName ^ 'gate.Bond'.
GateBond class >> descriptors
  ^ { PBRoleDescriptor named: 'a' target: 'gate.Item' with: { 'inverse' -> 'bonds' }.
      PBRoleDescriptor named: 'b' target: 'gate.Item' with: { 'inverse' -> 'bonded' }.
      PBFieldDescriptor named: 'code' type: 'str' }.

PBModule subclass: #GateUnidentifiedModule.
GateUnidentifiedModule class >> moduleName ^ 'gate_unidentified'.
GateUnidentifiedModule class >> depends ^ #('gate_base').
GateUnidentifiedModule class >> extensions ^ { GateLinkUnidentified }.
PBExtension subclass: #GateLinkUnidentified.
GateLinkUnidentified class >> extends ^ 'gate.Link'.
GateLinkUnidentified class >> entity ^ { 'identified' -> false }.

PBModule subclass: #GateIdentifiedModule.
GateIdentifiedModule class >> moduleName ^ 'gate_identified'.
GateIdentifiedModule class >> depends ^ #('gate_base').
GateIdentifiedModule class >> extensions ^ { GateBondIdentified }.
PBExtension subclass: #GateBondIdentified.
GateBondIdentified class >> extends ^ 'gate.Bond'.
GateBondIdentified class >> entity ^ { 'identified' -> true }.

PBModule subclass: #GatePeriodModule.
GatePeriodModule class >> moduleName ^ 'gate_period'.
GatePeriodModule class >> depends ^ #('gate_base').
GatePeriodModule class >> extensions ^ { GateItemPeriod }.
PBExtension subclass: #GateItemPeriod.
GateItemPeriod class >> extends ^ 'gate.Item'.
GateItemPeriod class >> entity ^ { 'validity' -> PBValidity default }.

PBModule subclass: #GateKeyedModule.
GateKeyedModule class >> moduleName ^ 'gate_keyed'.
GateKeyedModule class >> depends ^ #('gate_base').
GateKeyedModule class >> extensions ^ { GateBondKeyed }.
PBExtension subclass: #GateBondKeyed.
GateBondKeyed class >> extends ^ 'gate.Bond'.
GateBondKeyed class >> entity ^ { 'key' -> #('a' 'code') }.

PBModule subclass: #GateBondRuleModule.
GateBondRuleModule class >> moduleName ^ 'gate_bond_rule'.
GateBondRuleModule class >> depends ^ #('gate_base').
GateBondRuleModule class >> extensions ^ { GateBondRule }.
PBExtension subclass: #GateBondRule.
GateBondRule class >> extends ^ 'gate.Bond'.
GateBondRule class >> descriptors
  ^ { PBInvariant expression: 'code != ''''' with: { 'name' -> 'coded'. 'meaning' -> 'A bond has a code' } }.

PBModule subclass: #GateCountedModule.
GateCountedModule class >> moduleName ^ 'gate_counted'.
GateCountedModule class >> depends ^ #('gate_base').
GateCountedModule class >> extensions ^ { GateItemCounted }.
PBExtension subclass: #GateItemCounted.
GateItemCounted class >> extends ^ 'gate.Item'.
GateItemCounted class >> descriptors
  ^ { PBAggregateDescriptor named: 'fanout' with: { 'over' -> 'links_out'. 'count' -> true. 'maintained' -> true }.
      PBInvariant expression: 'fanout >= 0' with: { 'name' -> 'counted'. 'meaning' -> 'An item counts its links' } }.

PBModule subclass: #GateLowerModule.
GateLowerModule class >> moduleName ^ 'gate_lower'.
GateLowerModule class >> depends ^ #('gate_base').
GateLowerModule class >> extensions ^ { GateItemLower }.
PBExtension subclass: #GateItemLower.
GateItemLower class >> extends ^ 'gate.Item'.
GateItemLower class >> descriptors
  ^ { PBRelationDescriptor named: 'peers' target: 'gate.Item' with: { 'cardinality' -> '1..*' } }.

PBModule subclass: #GateTypedModule.
GateTypedModule class >> moduleName ^ 'gate_typed'.
GateTypedModule class >> depends ^ #('gate_base').
GateTypedModule class >> extensions ^ { GateItemTyped }.
PBExtension subclass: #GateItemTyped.
GateItemTyped class >> extends ^ 'gate.Item'.
GateItemTyped class >> descriptors ^ { PBFieldDescriptor named: 'label' type: 'str' }.
