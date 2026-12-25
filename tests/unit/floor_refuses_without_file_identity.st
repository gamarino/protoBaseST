"EXPECT-ERROR: protoBaseST 0.5.0 requires protoST 0.19.0 or later (protoIO 0.8.0); this protoST lacks BinaryFile >> isSameFileAs: (protoST 0.18.0), BinaryFile class >> options with #nonBlocking (protoST 0.18.0)."
"The floor check (src/protobase/floor.st): on a protoST without the open-file identity of BinaryFile and
 the open option #nonBlocking (0.17.x and older), Import from: 'protobase' refuses with PBNotSupportedError
 naming the floor and every missing capability. read_data_file (src/protobase/modules/base.st) opens a
 data file with #(#read #nonBlocking), so a FIFO cannot hold up the open, and checks the open file with
 stat, realPath and isSameFileAs: (rc6 modules/base.py:175-200).

 The missing capabilities are simulated, in this test only: before the import, this file redefines
 BinaryFile class >> canUnderstand: to deny isSameFileAs:, and BinaryFile class >> options to answer
 the list of protoST 0.17.6, which has no #nonBlocking (open:options: checks every option against it, so
 an open with #nonBlocking signals Error as on 0.17.6). On the real protoST 0.17.6 the refusal names
 both, with the other 0.18.0 and 0.19.0 pieces. Nothing in src/ knows of the simulation."
BinaryFile class >> canUnderstand: aSelector
  aSelector == #isSameFileAs: ifTrue: [^ false].
  ^ super canUnderstand: aSelector.
BinaryFile class >> options
  ^ #(#read #write #create #exclusive #truncate #append).

Import from: 'protobase'.
'protobase loaded below its floor' displayNl.
