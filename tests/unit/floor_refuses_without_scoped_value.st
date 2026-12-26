"EXPECT-ERROR: protoBaseST 0.6.0 requires protoST 0.19.0 or later (protoIO 0.8.0); this protoST lacks ScopedValue class >> default:, ScopedValue >> value:during: and value (protoST 0.19.0)."
"The floor check (src/protobase/floor.st): on a protoST without ScopedValue (0.18.0 and older), Import
 from: 'protobase' refuses with PBNotSupportedError naming the floor and the missing capability, before any
 other module loads. The purity and root-held scopes are ScopedValue bindings (decision P4-100); without
 the check, the import would fail at the first reference to ScopedValue with no word naming the floor.

 The missing capability is simulated, in this test only: before the import, this file redefines
 ScopedValue class >> canUnderstand: to deny value:during:, one of the selectors the floor check asks
 for. Nothing in src/ knows of the simulation. The real older binary (protoST 0.17.6) is checked by
 hand (Task 21 report): it refuses with this capability among the missing ones."
ScopedValue class >> canUnderstand: aSelector
  aSelector == #value:during: ifTrue: [^ false].
  ^ super canUnderstand: aSelector.

Import from: 'protobase'.
'protobase loaded below its floor' displayNl.
