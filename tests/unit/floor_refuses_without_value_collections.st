"EXPECT-ERROR: protoBaseST 0.7.0 requires protoST 0.20.0 or later (protoIO 0.8.0); this protoST lacks ValueSequence, ValueMap and ValueSet (protoST 0.20.0)."
"The floor check (src/protobase/floor.st): on a protoST without the value collections (0.19.3 and older), Import
 from: 'protobase' refuses with PBNotSupportedError naming the floor and the missing capability, before any other
 module loads. The verified catalog model is made of ValueSequences and of PBValueItemMaps, a value class over a
 ValueMap (itemmap.st; decisions V-30, V-33); without the check, the import would fail at the declaration of
 PBValueItemMap with no word naming the floor.

 The missing capability is simulated, in this test only: before the import, this file redefines
 ValueMap class >> canUnderstand: to deny withAt:put:, one of the selectors the floor check asks for. Nothing in
 src/ knows of the simulation. The real older binary (protoST 0.19.3) lacks the globals altogether, which the
 probe reads as missing too (Smalltalk at:ifAbsent:)."
ValueMap class >> canUnderstand: aSelector
  aSelector == #withAt:put: ifTrue: [^ false].
  ^ super canUnderstand: aSelector.

Import from: 'protobase'.
'protobase loaded below its floor' displayNl.
