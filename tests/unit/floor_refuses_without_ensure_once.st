"EXPECT-ERROR: protoBaseST 0.7.0 requires protoST 0.19.3 or later (protoIO 0.8.0); this protoST lacks ensure: runs a cleanup that returns after a normal exit once (protoST 0.19.1)."
"The floor check (src/protobase/floor.st, decision P5-50): on a protoST whose ensure: runs a cleanup twice when
 it returns or raises after a normal exit (0.19.0 and older), Import from: 'protobase' refuses with
 PBNotSupportedError naming the floor and the missing behaviour. protoBaseST commits in ensure: blocks; such a
 cleanup run twice would attempt a commit twice.

 The old behaviour is simulated, in this test only: before the import, this file redefines BlockClosure >>
 ensure: as protoST 0.19.0's primitive behaved, the cleanup of a normal exit run inside the region that runs it
 again on an abnormal exit, so a cleanup that returns (^) runs a second time. Nothing in src/ knows of the
 simulation. The real 0.19.0 binary is checked by hand (fix-wave report): it refuses with this behaviour and the
 JSON one among the missing."
BlockClosure >> ensure: aBlock
  | result |
  result := [| value | value := self value. aBlock value. value] ifCurtailed: [aBlock value].
  ^ result.

Import from: 'protobase'.
'protobase loaded below its floor' displayNl.
