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

"ew_intents (depends on ew_base; phase 5, Task 11 fix round 1): the Smalltalk version of
 tests/interop/rc6_entity_modules/ew_intents.py: ew.Box, whose intents answer the receiver (itself: the context,
 its_record: the context's record; both rc6's return self), a new record of its type (unchanged, bumped) or a value
 (label_of)."
PBModule subclass: #EwIntentsModule.
EwIntentsModule class >> moduleName ^ 'ew_intents'.
EwIntentsModule class >> depends ^ #('ew_base').
EwIntentsModule class >> extensions ^ { EwIntentsBox }.

PBExtension subclass: #EwIntentsBox.
EwIntentsBox class >> typeName ^ 'ew.Box'.
EwIntentsBox class >> descriptors
  ^ { PBFieldDescriptor named: 'label' type: 'str' with: { 'required' -> true }.
      PBFieldDescriptor named: 'qty' type: 'int' with: { 'default' -> 0 }.
      PBIntent named: 'itself' with: { 'meaning' -> 'Answer the receiver' } do: [:this | this].
      PBIntent named: 'its_record' with: { 'meaning' -> 'Answer the receiver''s record' } do: [:this | this record].
      PBIntent named: 'unchanged' with: { 'meaning' -> 'Answer a new record of the receiver''s class, unchanged' }
        do: [:this | this with: #()].
      PBIntent named: 'bumped' with: { 'meaning' -> 'Answer a new record with one more in qty' }
        do: [:this | this with: { 'qty' -> ((this record at: 'qty') + 1) }].
      PBIntent named: 'label_of' with: { 'meaning' -> 'Answer the label' } do: [:this | this record at: 'label'] }.

"er_rel (no dependencies; phase 5, Task 10): the Smalltalk version of tests/interop/rc6_entity_modules/er_rel.py,
 the model of the crossed scenario task10_relationship_writes, which the writes of Task 10 reach entirely
 (relationships with and without identity, a relationship key, a period, a lineage; no invariant, rule, D84 feature
 or version binding).

  er.Depot   name (required); lots (the inverse of er.Lot.depot)
  er.Good    name (required); lots, rates; stock, the maintained sum of qty over its lots
  er.Lot     a relationship without identity: roles good (inverse lots, indexing it by qty), depot (inverse lots);
             qty; key (good, depot)
  er.Rate    an identified relationship with a period of dates (starts, ends): roles good (inverse rates), depot;
             amount; key (good, depot)
  er.Maker   name (required); items (the inverse of er.Item.maker)
  er.Item    label (required)
  er.Bin     name (required); items (a set, the inverse of er.Item.bin), keyed by maker.name
  er.Shelf   name (required); items (ordered, the inverse of er.Item.shelf), keyed by maker.name"
PBModule subclass: #ErRelModule.
ErRelModule class >> moduleName ^ 'er_rel'.
ErRelModule class >> depends ^ #().
ErRelModule class >> extensions ^ { ErDepot. ErGood. ErLot. ErRate. ErMaker. ErItem. ErBin. ErShelf }.

PBExtension subclass: #ErDepot.
ErDepot class >> typeName ^ 'er.Depot'.
ErDepot class >> descriptors ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true } }.

PBExtension subclass: #ErGood.
ErGood class >> typeName ^ 'er.Good'.
ErGood class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBAggregateDescriptor named: 'stock' with: { 'over' -> 'lots'. 'sum' -> 'qty'. 'maintained' -> true } }.

PBRelationship subclass: #ErLot.
ErLot class >> typeName ^ 'er.Lot'.
ErLot class >> entity ^ { 'key' -> #('good' 'depot') }.
ErLot class >> descriptors
  ^ { PBRoleDescriptor named: 'good' target: 'er.Good' with: { 'inverse' -> 'lots'. 'index_by' -> #('qty') }.
      PBRoleDescriptor named: 'depot' target: 'er.Depot' with: { 'inverse' -> 'lots' }.
      PBFieldDescriptor named: 'qty' type: 'int' }.

PBRelationship subclass: #ErRate.
ErRate class >> typeName ^ 'er.Rate'.
ErRate class >> entity
  ^ { 'identified' -> true. 'key' -> #('good' 'depot').
      'validity' -> (PBValidity start: 'starts' end: 'ends' kind: 'date') }.
ErRate class >> descriptors
  ^ { PBRoleDescriptor named: 'good' target: 'er.Good' with: { 'inverse' -> 'rates' }.
      PBRoleDescriptor named: 'depot' target: 'er.Depot'.
      PBFieldDescriptor named: 'amount' type: 'int'.
      PBFieldDescriptor named: 'starts' type: 'date' with: { 'required' -> true }.
      PBFieldDescriptor named: 'ends' type: 'date' }.

PBExtension subclass: #ErMaker.
ErMaker class >> typeName ^ 'er.Maker'.
ErMaker class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'items' target: 'er.Item' with: { 'cardinality' -> '0..1-to-many'. 'inverse' -> 'maker' } }.

PBExtension subclass: #ErItem.
ErItem class >> typeName ^ 'er.Item'.
ErItem class >> descriptors ^ { PBFieldDescriptor named: 'label' type: 'str' with: { 'required' -> true } }.

PBExtension subclass: #ErBin.
ErBin class >> typeName ^ 'er.Bin'.
ErBin class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'items' target: 'er.Item'
        with: { 'cardinality' -> '0..1-to-many'. 'inverse' -> 'bin'. 'index_by' -> #('maker.name') } }.

PBExtension subclass: #ErShelf.
ErShelf class >> typeName ^ 'er.Shelf'.
ErShelf class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'items' target: 'er.Item'
        with: { 'cardinality' -> '0..1-to-many'. 'inverse' -> 'shelf'. 'ordered' -> true. 'index_by' -> #('maker.name') } }.

"ew_self (no dependencies; phase 5, Task 19 fix round 1): the Smalltalk version of
 tests/interop/rc6_entity_modules/ew_self.py. ew.Person: a required name; the ordered end friends (many-to-many),
 its own inverse."
PBModule subclass: #EwSelfModule.
EwSelfModule class >> moduleName ^ 'ew_self'.
EwSelfModule class >> depends ^ #().
EwSelfModule class >> extensions ^ { EwSelfPerson }.

PBExtension subclass: #EwSelfPerson.
EwSelfPerson class >> typeName ^ 'ew.Person'.
EwSelfPerson class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str' with: { 'required' -> true }.
      PBRelationDescriptor named: 'friends' target: 'ew.Person'
        with: { 'cardinality' -> 'many-to-many'. 'inverse' -> 'friends'. 'ordered' -> true } }.

"ew_cyc_x and ew_cyc_y (no dependencies; phase 5, Task 19 fix round 1): the Smalltalk versions of
 tests/interop/rc6_entity_modules/ew_cyc_x.py and ew_cyc_y.py, as reg7_cyc_x and reg7_cyc_y: each is valid alone,
 and together their registry-name parents form a cycle."
PBModule subclass: #EwCycXModule.
EwCycXModule class >> moduleName ^ 'ew_cyc_x'.
EwCycXModule class >> depends ^ #().
EwCycXModule class >> extensions ^ { EwCycX }.
PBExtension subclass: #EwCycX.
EwCycX class >> extends ^ 'ew.CycX'.
EwCycX class >> parents ^ #('ew.CycY').
EwCycX class >> side ^ 'x'.

PBModule subclass: #EwCycYModule.
EwCycYModule class >> moduleName ^ 'ew_cyc_y'.
EwCycYModule class >> depends ^ #().
EwCycYModule class >> extensions ^ { EwCycY }.
PBExtension subclass: #EwCycY.
EwCycY class >> extends ^ 'ew.CycY'.
EwCycY class >> parents ^ #('ew.CycX').
EwCycY class >> side ^ 'y'.

"ew_code (no dependencies; phase 5, Task 19 fix round 1): the Smalltalk version of
 tests/interop/rc6_entity_modules/ew_code.py. ew.CodeBox: a required label; the intent label_of, which the module's
 own registry extension of ew.CodeBox shadows with the plain value 'v2' (a registry attribute contributes nothing to
 the semantic catalog, so the install stores the intent)."
PBModule subclass: #EwCodeModule.
EwCodeModule class >> moduleName ^ 'ew_code'.
EwCodeModule class >> depends ^ #().
EwCodeModule class >> extensions ^ { EwCodeBox. EwCodeBoxPlain }.

PBExtension subclass: #EwCodeBox.
EwCodeBox class >> typeName ^ 'ew.CodeBox'.
EwCodeBox class >> descriptors
  ^ { PBFieldDescriptor named: 'label' type: 'str' with: { 'required' -> true }.
      PBIntent named: 'label_of' with: { 'meaning' -> 'Answer the label' } do: [:this | this record at: 'label'] }.

PBExtension subclass: #EwCodeBoxPlain.
EwCodeBoxPlain class >> extends ^ 'ew.CodeBox'.
EwCodeBoxPlain class >> label_of ^ 'v2'.

"ew_chain_<k> (k from 1 to 65; no dependencies, no declaration; phase 5, Task 19 fix round 1): the Smalltalk version
 of tests/interop/rc6_entity_modules/ew_chain.py. EwChainModule is abstract (no module name); the subclass EwChain<k>
 declares ew_chain_<k>.

 EwChainDirectory is the module directory of the case that uses them ('directory': 'chain'): base, ew_base, ew_self
 and the 65 chain modules, compiled once when it is made, so a lookup is a dictionary read (a directory over the
 image's classes scans them all at each lookup, which 64 import rounds of growing lists make too slow for a crossed
 part). Its lookup of ew_chain_<k> is the counterpart of the Python module's import: it then evaluates the hook a
 case set on this directory with k (hook:), unset while the hook runs, so that the install the hook makes looks the
 modules up without calling it again. The hook is the directory's own (an Atom of the instance, re-review R5: it was
 a class variable, process-wide state), and a lookup that evaluates it under the space root is an Error: rc6 imports
 a module only outside its commit lock, so a hook run there would model nothing rc6 does."
PBModule subclass: #EwChainModule.
EwChainModule class >> chainIndex ^ (self name asString copyFrom: 8 to: self name size) asNumber.
EwChainModule class >> moduleName
  self == EwChainModule ifTrue: [^ nil].
  ^ 'ew_chain_' , self chainIndex printString.
EwChainModule class >> depends ^ #().
EwChainModule class >> extensions ^ #().

PBModuleDirectory subclass: #EwChainDirectory instanceVariableNames: 'hook'.
EwChainDirectory class >> fresh
  ^ (self withAll: (({ PBBaseModule. EwBaseModule. EwSelfModule } , ((1 to: 65) collect: [:k |
      Smalltalk at: ('EwChain' , k printString) asSymbol])) collect: [:each | each declaration])) _setHook.
EwChainDirectory >> _setHook
  hook := Atom on: nil.
EwChainDirectory >> hook: aBlockOrNil
  hook swap: [:old | aBlockOrNil].
EwChainDirectory >> declarationNamed: aName
  | found current |
  found := super declarationNamed: aName.
  current := hook value.
  (current notNil and: [found notNil and: [aName beginsWith: 'ew_chain_']]) ifTrue: [
    PBRootHeld isHeld ifTrue: [^ Error signal: 'EwChainDirectory: ' , aName , ' was looked up under the space root'].
    (hook value: nil ifCurrent: current) ifTrue: [
      [current value: (aName copyFrom: 10 to: aName size) asNumber] ensure: [hook value: current ifCurrent: nil]]].
  ^ found.
EwChainModule subclass: #EwChain1.
EwChainModule subclass: #EwChain2.
EwChainModule subclass: #EwChain3.
EwChainModule subclass: #EwChain4.
EwChainModule subclass: #EwChain5.
EwChainModule subclass: #EwChain6.
EwChainModule subclass: #EwChain7.
EwChainModule subclass: #EwChain8.
EwChainModule subclass: #EwChain9.
EwChainModule subclass: #EwChain10.
EwChainModule subclass: #EwChain11.
EwChainModule subclass: #EwChain12.
EwChainModule subclass: #EwChain13.
EwChainModule subclass: #EwChain14.
EwChainModule subclass: #EwChain15.
EwChainModule subclass: #EwChain16.
EwChainModule subclass: #EwChain17.
EwChainModule subclass: #EwChain18.
EwChainModule subclass: #EwChain19.
EwChainModule subclass: #EwChain20.
EwChainModule subclass: #EwChain21.
EwChainModule subclass: #EwChain22.
EwChainModule subclass: #EwChain23.
EwChainModule subclass: #EwChain24.
EwChainModule subclass: #EwChain25.
EwChainModule subclass: #EwChain26.
EwChainModule subclass: #EwChain27.
EwChainModule subclass: #EwChain28.
EwChainModule subclass: #EwChain29.
EwChainModule subclass: #EwChain30.
EwChainModule subclass: #EwChain31.
EwChainModule subclass: #EwChain32.
EwChainModule subclass: #EwChain33.
EwChainModule subclass: #EwChain34.
EwChainModule subclass: #EwChain35.
EwChainModule subclass: #EwChain36.
EwChainModule subclass: #EwChain37.
EwChainModule subclass: #EwChain38.
EwChainModule subclass: #EwChain39.
EwChainModule subclass: #EwChain40.
EwChainModule subclass: #EwChain41.
EwChainModule subclass: #EwChain42.
EwChainModule subclass: #EwChain43.
EwChainModule subclass: #EwChain44.
EwChainModule subclass: #EwChain45.
EwChainModule subclass: #EwChain46.
EwChainModule subclass: #EwChain47.
EwChainModule subclass: #EwChain48.
EwChainModule subclass: #EwChain49.
EwChainModule subclass: #EwChain50.
EwChainModule subclass: #EwChain51.
EwChainModule subclass: #EwChain52.
EwChainModule subclass: #EwChain53.
EwChainModule subclass: #EwChain54.
EwChainModule subclass: #EwChain55.
EwChainModule subclass: #EwChain56.
EwChainModule subclass: #EwChain57.
EwChainModule subclass: #EwChain58.
EwChainModule subclass: #EwChain59.
EwChainModule subclass: #EwChain60.
EwChainModule subclass: #EwChain61.
EwChainModule subclass: #EwChain62.
EwChainModule subclass: #EwChain63.
EwChainModule subclass: #EwChain64.
EwChainModule subclass: #EwChain65.

"t19_lc_grade_key.py (Task 19 fix round 1): the stored relationship acme.lc.Item given the key (basket, grade), over a
 field a change of type may have moved (rc6 migrations.py:978)."
PBModule subclass: #T19LcGradeKeyModule.
T19LcGradeKeyModule class >> moduleName ^ 't19_lc_grade_key'.
T19LcGradeKeyModule class >> depends ^ #('acme_lc').
T19LcGradeKeyModule class >> extensions ^ { T19LcItemGradeKey }.
PBExtension subclass: #T19LcItemGradeKey.
T19LcItemGradeKey class >> extends ^ 'acme.lc.Item'.
T19LcItemGradeKey class >> entity ^ { 'key' -> #('basket' 'grade') }.
