"EXPECT: ok 6"
"read_data_file's open-then-verify against a file that changes between the check and the open (phase 4,
 Task 21; proto_db v2.0.0rc6 proto_db/modules/base.py:153-200, review I2 there; rc6
 tests/unit/test_base_module.py, test_a_swap_between_the_check_and_the_open_is_refused, both locate
 parameters, and test_the_fallback_location_refuses_a_file_replaced_after_the_open).

 After the path checks, PBDataFile opens the file, checks that the open file is a regular file and that its
 real location, taken from the open descriptor, is inside the module's directory, and reads from that
 descriptor. Where the platform cannot tell a descriptor's path (BinaryFile >> realPath answers nil), it
 takes the real path after the open instead and accepts it only when it names the very file opened
 (BinaryFile >> isSameFileAs:, os.path.samestat). No check depends on the file staying put after it.

 The changes are made by seams, never by timing, as proto_db's test monkeypatches base._open,
 base._descriptor_path and base._realpath_after_open: this file redefines PBDataFile class >> _open:,
 _descriptorPathOf: and _realPathAfterOpen:in:, each the one line of src/protobase/modules/base.st with a
 hook that SwapSeams holds. With no hook set, each does what the library does. The swap retargets an in-tree
 symbolic link outside the tree inside the open seam, just before the open (FileSystem replace:with:, an
 atomic rename, os.replace in proto_db). base_module.st checks the reads with the seams untouched."
Import from: 'protobase'.
Import from: '_check'.

"The hooks of the seams (test state only)."
Object subclass: #SwapSeams instanceVariableNames: '' classVariableNames: 'BeforeOpen NoDescriptor AfterOpen'.
SwapSeams class >> beforeOpen ^ BeforeOpen.
SwapSeams class >> beforeOpen: aBlockOrNil BeforeOpen := aBlockOrNil.
SwapSeams class >> noDescriptor ^ NoDescriptor == true.
SwapSeams class >> noDescriptor: aBoolean NoDescriptor := aBoolean.
SwapSeams class >> afterOpen ^ AfterOpen.
SwapSeams class >> afterOpen: aBlockOrNil AfterOpen := aBlockOrNil.

PBDataFile class >> _open: aPath
  SwapSeams beforeOpen isNil ifFalse: [SwapSeams beforeOpen value: aPath].
  ^ BinaryFile open: aPath options: self openOptions.
PBDataFile class >> _descriptorPathOf: anOpenFile
  SwapSeams noDescriptor ifTrue: [^ nil].
  ^ anOpenFile realPath.
PBDataFile class >> _realPathAfterOpen: aPath in: aDirectory
  SwapSeams afterOpen isNil ifFalse: [^ SwapSeams afterOpen value: aPath].
  ^ self realPathOf: aPath in: aDirectory.

| c errorOf sh lf helloText tree pkg outside link files t modules roots tmp space db plain view leaves swapped
  fresh opened swapRuns |
c := Check new.
errorOf := [:aBlock | [aBlock value] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
sh := [:command :arguments | (OSProcess run: command arguments: arguments) exitCode = 0].
lf := String with: Character lf.
helloText := 'hello ' , (String with: (Character value: 233)) , lf.

"--- the tree (proto_db's fixture tree: pkg/ with the module reg9_files and its data, outside/) ---"
tree := (FileSystem temp / ('pbst-base-swap-' , Smalltalk pid printString , '-'
  , Time microsecondClockValue printString)) pathString.
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
pkg := tree , '/pkg'.
outside := tree , '/outside'.
{ pkg , '/data/sub'. outside } do: [:each | (FileReference path: each) ensureCreateDirectory].
(FileReference path: pkg , '/data/hello.txt') contents: helloText.
(FileReference path: pkg , '/data/sub/deep.txt') contents: 'deep'.
(FileReference path: outside , '/secret.txt') contents: 'secret'.
link := pkg , '/data/swap.txt'.
c that: 'the in-tree link swap.txt is made'
  is: (sh value: 'ln' value: { '-s'. pkg , '/data/hello.txt'. link }) equals: true.
pkg := (FileReference path: pkg) realPath pathString.
outside := (FileReference path: outside) realPath pathString.
link := pkg , '/data/swap.txt'.
(FileReference path: pkg , '/reg9_files.st') contents: 'PBModule subclass: #Reg9FilesModule.
Reg9FilesModule class >> moduleName ^ ''reg9_files''.
Reg9FilesModule class >> dataDirectory ^ ''' , pkg , '''.
Reg9FilesModule class >> extensions ^ { Reg9FilesThing }.
PBExtension subclass: #Reg9FilesThing.
Reg9FilesThing class >> extends ^ ''reg9.Thing''.
Reg9FilesThing class >> hello ^ [:this | this read_data_file: ''data/hello.txt''].
Reg9FilesThing class >> fetch ^ [:this :path | this read_data_file: path].
'.
files := Import from: pkg , '/reg9_files'.

"--- a snapshot whose registry lists base and reg9_files (as base_module.st builds it) ---"
t := [:items | PBTuple withAll: items].
modules := [:pairs | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (t value: pairs) })].
roots := [:list | PBDictionary new setAt: '__currentModules' value: (modules value: list)].
tmp := FileReference path: tree , '/space'.
tmp ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString) modules: { PBBaseModule. files Reg9FilesModule }.
db := space newDatabase: 'db'.
plain := PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'base'. t value: #() }. t value: { 'reg9_files'. t value: #() } })
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db.
view := plain view: (PBObject withAll: #() parents: { 'reg9.Thing' }).
leaves := 'PBValidationError: read_data_file(): the path ''data/swap.txt'' leaves the directory of module ''reg9_files'' ('
  , pkg , ')'.

"The swap: the first open of swap.txt retargets the link outside the tree just before it opens (rc6
 swapping_open); swapped records that it ran."
swapped := Atom on: 0.
fresh := [:name :target | | p |
  p := pkg , '/data/' , name.
  (sh value: 'ln' value: { '-s'. target. p }) ifFalse: [Error signal: 'ln -s failed for ' , p].
  FileSystem replace: p with: link].

"=== test_a_swap_between_the_check_and_the_open_is_refused, both locate parameters ==="
swapRuns := #('native' 'fallback') collect: [:locate | | run |
  fresh value: 'swap-' , locate , '.reset' value: pkg , '/data/hello.txt'.
  SwapSeams noDescriptor: locate = 'fallback'.
  "Before the swap, the link reads the in-tree file with this locate parameter (the descriptor, or the fallback)."
  opened := view fetch: 'data/swap.txt'.
  swapped swap: [:n | 0].
  SwapSeams beforeOpen: [:path |
    ((path endsWith: '/swap.txt') and: [swapped value = 0]) ifTrue: [
      fresh value: 'swap-' , locate , '.tmp' value: outside , '/secret.txt'.
      swapped swap: [:n | n + 1]]].
  run := { locate. opened. errorOf value: [view fetch: 'data/swap.txt']. swapped value }.
  SwapSeams beforeOpen: nil.
  SwapSeams noDescriptor: false.
  run].
c that: 'a swap between the check and the open is refused'
  is: swapRuns equals: { { 'native'. helloText. leaves. 1 }. { 'fallback'. helloText. leaves. 1 } }.
c that: 'the swap retargeted the link outside the tree; each read answered the refusal, which holds none of the secret''s bytes'
  is: { (FileReference path: link) realPath pathString.
    swapRuns collect: [:run | ((run at: 3) isString and: [(run at: 3) includesSubstring: 'secret']) not] }
  equals: { outside , '/secret.txt'. #(true true) }.

"=== test_the_fallback_location_refuses_a_file_replaced_after_the_open ==="
SwapSeams noDescriptor: true.
SwapSeams afterOpen: [:path | (FileReference path: pkg , '/data/sub/deep.txt') realPath pathString].
c that: 'the fallback location refuses a file replaced after the open'
  is: (errorOf value: [view hello])
  equals: 'PBValidationError: read_data_file(): the file ''data/hello.txt'' of module ''reg9_files'' changed while it was opened'.
SwapSeams afterOpen: nil.
c that: 'the fallback location reads the file when the real path names the file opened'
  is: { view hello. view fetch: 'data/sub/deep.txt' } equals: { helloText. 'deep' }.
SwapSeams noDescriptor: false.
c that: 'with the seams unset the descriptor locates the file'
  is: { view hello. view fetch: 'data/sub/../hello.txt' } equals: { helloText. helloText }.

space close.
c report displayNl
] ensure: [(FileReference path: tree) deleteAll].
