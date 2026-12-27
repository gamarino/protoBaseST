"-- tests/fixtures/modules/entity_fixtures.st: the registry module of the entity-write tests (phase 5, Task 9) --

The Smalltalk version of tests/interop/rc6_entity_modules/ew_base.py, declaration for declaration: the model of
tests/unit/entity_writes.st and tests/unit/entity_writes_concurrency.st, which every write of Task 9 reaches entirely
(no invariant, rule, D84 feature, key, end index, period, identity or version binding).

  ew.Region   name (required); shops (one-to-many, inverse region); stock, the maintained sum of its shops' stock
  ew.Shop     name (required), city; region (many-to-one); items (one-to-many, ordered, inverse shop); stock, the
              maintained sum of qty over the active items; count, the maintained number of items
  ew.Item     label (required), qty (int, default 0), price (decimal), weight (float), active (bool, default true),
              since (date), note (str, unknown_allowed); shop (many-to-one, ordered); maker (1..*-to-0..1, inverse
              made)
  ew.Maker    name (required); made (0..1-to-1..*, inverse maker); total, the maintained sum of qty over made
  ew.Tag      name (required), code (int)"

Import from: 'protobase'.

PBModule subclass: #EwBaseModule.
EwBaseModule class >> moduleName ^ 'ew_base'.
EwBaseModule class >> depends ^ #().
EwBaseModule class >> extensions ^ { EwRegion. EwShop. EwItem. EwMaker. EwTag }.

PBExtension subclass: #EwRegion.
EwRegion class >> typeName ^ 'ew.Region'.
EwRegion class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'shops' target: 'ew.Shop' with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'region' }.
      PBAggregateDescriptor named: 'stock' with: { 'over' -> 'shops'. 'sum' -> 'stock'. 'maintained' -> true } }.

PBExtension subclass: #EwShop.
EwShop class >> typeName ^ 'ew.Shop'.
EwShop class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBFieldDescriptor named: 'city' type: 'str'.
      PBRelationDescriptor named: 'region' target: 'ew.Region' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'shops' }.
      PBRelationDescriptor named: 'items' target: 'ew.Item'
        with: { 'cardinality' -> 'one-to-many'. 'inverse' -> 'shop'. 'ordered' -> true }.
      PBAggregateDescriptor named: 'stock' with: { 'over' -> 'items'. 'sum' -> 'qty'. 'where' -> 'active'. 'maintained' -> true }.
      PBAggregateDescriptor named: 'count' with: { 'over' -> 'items'. 'count' -> true. 'maintained' -> true } }.

PBExtension subclass: #EwItem.
EwItem class >> typeName ^ 'ew.Item'.
EwItem class >> descriptors
  ^ { PBFieldDescriptor named: 'label' type: 'str' with: { 'required' -> true }.
      PBFieldDescriptor named: 'qty' type: 'int' with: { 'default' -> 0 }.
      PBFieldDescriptor named: 'price' type: 'decimal'.
      PBFieldDescriptor named: 'weight' type: 'float'.
      PBFieldDescriptor named: 'active' type: 'bool' with: { 'default' -> true }.
      PBFieldDescriptor named: 'since' type: 'date'.
      PBFieldDescriptor named: 'note' type: 'str' with: { 'unknown_allowed' -> true }.
      PBRelationDescriptor named: 'shop' target: 'ew.Shop'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'items'. 'ordered' -> true }.
      PBRelationDescriptor named: 'maker' target: 'ew.Maker' with: { 'cardinality' -> '1..*-to-0..1'. 'inverse' -> 'made' } }.

PBExtension subclass: #EwMaker.
EwMaker class >> typeName ^ 'ew.Maker'.
EwMaker class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'made' target: 'ew.Item' with: { 'cardinality' -> '0..1-to-1..*'. 'inverse' -> 'maker' }.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'made'. 'sum' -> 'qty'. 'maintained' -> true } }.

PBExtension subclass: #EwTag.
EwTag class >> typeName ^ 'ew.Tag'.
EwTag class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBFieldDescriptor named: 'code' type: 'int' }.

"ew_late (depends on ew_base; phase 5, Task 9 fix round 1): the Smalltalk version of
 tests/interop/rc6_entity_modules/ew_late.py. It adds maintained aggregates to types that already have entities when
 it is installed (rc6 acme_late_count): ew.Shop active_count, the number of its active items; ew.Maker made_count,
 the number of its items."
PBModule subclass: #EwLateModule.
EwLateModule class >> moduleName ^ 'ew_late'.
EwLateModule class >> depends ^ #('ew_base').
EwLateModule class >> extensions ^ { EwLateShop. EwLateMaker }.

PBExtension subclass: #EwLateShop.
EwLateShop class >> typeName ^ 'ew.Shop'.
EwLateShop class >> descriptors
  ^ { PBAggregateDescriptor named: 'active_count' with: { 'over' -> 'items'. 'where' -> 'active'. 'count' -> true. 'maintained' -> true } }.

PBExtension subclass: #EwLateMaker.
EwLateMaker class >> typeName ^ 'ew.Maker'.
EwLateMaker class >> descriptors
  ^ { PBAggregateDescriptor named: 'made_count' with: { 'over' -> 'made'. 'count' -> true. 'maintained' -> true } }.
