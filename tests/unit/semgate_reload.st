"EXPECT: ok 3"
"PBSemanticWriteGate's PassingOperations is computed again at every load (values phases 1-3, decision V-9; phase 2
 review, deferred item 12). The Set is a class variable, made by _initializePassing when semgate.st loads, and a
 class variable survives the class's redefinition: a semgate.st re-loaded with a key refused again runs
 _initializePassing over the new tables, which must replace the Set of the earlier load, or check: would answer
 true at once for an operation the new tables refuse (a fail-open shortcut).

 The re-load is simulated without re-filing semgate.st: ReloadedGate, defined when this file loads, is the gate with
 the first feature key refused (with a reason, as refusalReasons requires) and shares the gate's class variable.
 Its _initializePassing is the load-time initializer running over those tables. Afterwards the gate's own
 initializer runs again, and the gate answers as before."
Import from: 'protobase'.
Import from: '_check'.

PBSemanticWriteGate subclass: #ReloadedGate.

"The feature key this simulated load refuses."
ReloadedGate class >> refusedKey
  ^ PBSemanticWriteGate _featureRows first first.

ReloadedGate class >> enabledKeys
  ^ super enabledKeys reject: [:key | key = self refusedKey].

ReloadedGate class >> refusalReasons
  ^ { ('feature ' , self refusedKey asString) -> 'refused again by a re-load (test)' }.

| c refusal before |
c := Check new.
refusal := [:aBlock | [aBlock value] on: Error do: [:e | e return: { e class name. e messageText }]].
before := { PBSemanticWriteGate _passingOperations size. refusal value: [PBSemanticWriteGate check: #create] }.
ReloadedGate _initializePassing.
c that: 'a load over tables with a feature refused again computes the Set again: it is empty'
  is: ReloadedGate _passingOperations size equals: 0.
c that: 'so check: walks the new tables and refuses, under the refused feature, with its text'
  is: (refusal value: [ReloadedGate check: #create])
  equals: { #PBNotSupportedError. ReloadedGate textOf: { ReloadedGate refusedKey } }.
PBSemanticWriteGate _initializePassing.
c that: 'the gate''s own load computes it again over its tables: 19 operations, create answered at once'
  is: { PBSemanticWriteGate _passingOperations size. refusal value: [PBSemanticWriteGate check: #create] }
  equals: { 19. true }.
c report displayNl.
