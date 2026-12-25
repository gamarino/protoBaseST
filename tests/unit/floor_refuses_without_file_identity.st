"EXPECT-ERROR: protoBaseST 0.5.0 requires protoST 0.19.0 or later (protoIO 0.8.0); this protoST lacks BinaryFile >> isSameFileAs: (protoST 0.18.0), BinaryFile class >> open:options: with #nonBlocking (protoST 0.18.0)."
"The floor check (src/protobase/floor.st): on a protoST without the open-file identity of BinaryFile and
 the open option #nonBlocking (0.17.x and older), Import from: 'protobase' refuses with PBNotSupportedError
 naming the floor and every missing capability. read_data_file (src/protobase/modules/base.st) opens a
 data file with #(#read #nonBlocking), so a FIFO cannot hold up the open, and checks the open file with
 stat, realPath and isSameFileAs: (rc6 modules/base.py:175-200).

 The missing capabilities are simulated, in this test only: before the import, this file redefines
 BinaryFile class >> canUnderstand: to deny isSameFileAs:, and BinaryFile class >> open:options: to
 refuse every open as protoST 0.17 refuses the option #nonBlocking (Error 'BinaryFile: unknown option
 #nonBlocking'). Nothing in src/ knows of the simulation."
BinaryFile class >> canUnderstand: aSelector
  aSelector == #isSameFileAs: ifTrue: [^ false].
  ^ super canUnderstand: aSelector.
BinaryFile class >> open: aPath options: anArray
  ^ Error signal: 'BinaryFile: unknown option #nonBlocking'.

Import from: 'protobase'.
'protobase loaded below its floor' displayNl.
