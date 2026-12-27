"-- modules/base.st: the registry module base --

proto_db v2.0.0rc6 proto_db/modules/base.py (rulings R204-R209), in the Smalltalk module spelling (S1,
decision P2-1). base is installed first, with no dependencies, in every database that installs a module,
and the registry name base is the implicit last parent of every other registry name (R204,
PBRegistry >> parentsOf:): an object whose parents reach a registry name finds base's definitions last,
after every module's, so a module may override them and reach them with inherited. An object with no
registry-name parent never reaches base. src/protobase.st imports this file, so every program has
PBBaseModule in its image (PBModuleDirectory image); no other class may declare the module base.

  PBBaseModule      the module base: moduleName 'base', no dependencies, one extension
  PBBaseModuleBase  its extension of the registry name base: one definition, read_data_file
  PBDataFile        what read_data_file does (class side only)

Definitions
  this read_data_file: aPath [module: aModuleName] [binary: aBoolean]
    Python's read_data_file(self, path, *, module=None, binary=False): the data file aPath of the registry
    module aModuleName, by default the module of the registry method that asked (R208). Other modules
    override it and reach the next definition with this inherited read_data_file: path module: m binary: b.

PBDataFile class >> read: aPath for: aView keywords: aDictionary runs base.py's Base.read_data_file in its
order: the keywords (module, binary; another is PBValidationError, Python's TypeError); a registry (none is
PBUserError 'read_data_file() called with no registry current', base.py:213-214); the asking module
when module is nil (_asking_module, base.py:85-101); the module's directory (_module_directory, :104-120);
the path checks (_checked_path, :123-150, proto_db's texts); and the read by open-then-verify (_read_inside,
:175-200; phase 4, Task 21, which retired the PBNotSupportedError of decision P2-4 when protoST 0.18.0 gave
BinaryFile >> stat, realPath, isSameFileAs: and the open option #nonBlocking).

The read (readInside:module:path:joined:). The joined path is opened with #(#read #nonBlocking) (O_RDONLY |
O_NONBLOCK | O_NOCTTY, proto_db's _FLAGS), so a FIFO cannot hold up the open. The open file must be a regular
file (BinaryFile >> stat, its first element, read from the descriptor; a FIFO, a device, a directory:
PBValidationError 'read_data_file(): the path <repr> of module <m> is not a regular file'). Its real location
is taken from the open descriptor (BinaryFile >> realPath: Linux /proc/self/fd, macOS F_GETPATH, Windows
GetFinalPathNameByHandleW) and checked again to be inside the module's directory; where the platform cannot
tell (realPath answers nil), the real path after the open is checked instead and accepted only when it names
the very file opened (BinaryFile >> isSameFileAs:, os.path.samestat; else PBValidationError
'read_data_file(): the file <repr> of module <m> changed while it was opened'). The content is read from that
descriptor, so no check depends on the file staying put after it: a component swapped between the path check
and the open is refused. A file that does not exist, or that the system cannot open, raises the error of the
open unchanged (FileDoesNotExist, FileSystemError), as proto_db raises the OSError of os.open; content that
is not UTF-8 is the error of utf8Decoded. BinaryFile >> stat elements 5 and 6 say how the descriptor was
opened, not access(2), and are not used. The open, the descriptor's path and the real path after the open
are each one seam method (_open:, _descriptorPathOf:, _realPathAfterOpen:in:), as proto_db's _open,
_descriptor_path and _realpath_after_open are hooks its tests replace (tests/unit/base_module_swap.st).

The asking module. protoST has no thisContext, so the calling frames are the views the registry passes to
methods: a view a method runs on knows its running extension, the definition it runs and the view the message
was sent to (PBObjectView >> _running, _invoked, _caller). The walk starts at the view read_data_file runs on
and goes to the caller while the frame runs a definition named read_data_file (an override passing the
request on); the first other frame's module asks. A frame answers its running extension only while its method
is active, so neither a view made by a reader (aSnapshot view:) nor a receiver that escaped its method after the
method returned is a registry method: PBUserError 'read_data_file called outside a registry method: pass
module: to name the registry module whose data file it reads' (proto_db names the calling code,
base.py:97-101). A helper that a method calls with its receiver during the method asks as that method, where
proto_db's frame walk stops at the helper and refuses: only the immediate sender, which needs thisContext,
tells them apart (deviations.md).

The module's directory. The module must be in the registry the view reads through (PBValidationError
'read_data_file(): module <m> is not in the registry <key>', the key as Python's tuple); its declaration's
dataDirectory (PBModule class >> dataDirectory, a String or a FileReference) is resolved with
FileReference >> realPath and must be a directory: none is PBNotSupportedError 'read_data_file(): module <m>
has no directory (its module class declares no dataDirectory)', one that is not a directory says so. A
relative dataDirectory is resolved against the working directory of the process. base itself declares none:
proto_db's base reads from its Python package directory, which holds no data files.

The path checks (base.py:123-150). PBValidationError, proto_db's texts, values quoted with Python's repr:
not a non-empty String ('the path must be a non-empty str, not <repr>'; a Symbol is not a str either); a NUL
character; absolute in POSIX or Windows form on every platform (a first character / or \, or : as the second
character, which is a drive for ntpath.splitdrive: C:x, C:\x; a UNC path starts with \); and a path whose
real path (realPathOf:in:, CPython's non-strict os.path.realpath: symbolic links resolved, the missing tail
folded, a link of a loop kept unresolved) is not the directory or inside it ('the
path <repr> leaves the directory of module <m> (<directory>)'). A symbolic link that stays inside passes."

Import from: 'protobase/errors'.
Import from: 'protobase/codec'.
Import from: 'protobase/modreg'.
Import from: 'protobase/extensions'.

"=== PBBaseModule ================================================================"

PBModule subclass: #PBBaseModule.

PBBaseModule class >> moduleName
  ^ PBRegistry base.

PBBaseModule class >> extensions
  ^ { PBBaseModuleBase }.

"=== PBBaseModuleBase ============================================================"

PBExtension subclass: #PBBaseModuleBase.

PBBaseModuleBase class >> extends
  ^ PBRegistry base.

"this read_data_file: 'views/order.xml', or with module: and/or binary: (proto_db R206-R209)."
PBBaseModuleBase class >> read_data_file
  ^ [:this :path :keywords | PBDataFile read: path for: this keywords: keywords].

"=== PBDataFile =================================================================="

Object subclass: #PBDataFile.

PBDataFile class >> new
  ^ PBUserError signal: 'PBDataFile has no instances: PBDataFile read:for:keywords: is base''s read_data_file'.

"The name of base's definition."
PBDataFile class >> definitionName
  ^ 'read_data_file'.

"The keywords read_data_file takes besides the path."
PBDataFile class >> keywords
  ^ #('module' 'binary').

"base's read_data_file for aView (the view the method runs on) with the path aPath and the keywords
 aDictionary (keyword without its colon -> value): the checks of base.py in its order, then the read
 (readInside:module:path:joined:): a String decoded as UTF-8, or the ByteArray when binary is true."
PBDataFile class >> read: aPath for: aView keywords: aDictionary
  | module directory data |
  (aDictionary keys asArray reject: [:each | self keywords includes: each]) do: [:each |
    ^ PBValidationError signal: self definitionName , '() got an unexpected keyword argument '
      , (PBCodec _pyRepr: each)].
  aView registry isNil ifTrue: [^ PBUserError signal: 'read_data_file() called with no registry current'].
  module := aDictionary at: 'module' ifAbsent: [nil].
  module isNil ifTrue: [module := self askingModuleOf: aView].
  directory := self directoryOf: module in: aView registry.
  data := self readInside: directory module: module path: aPath
    joined: (self checkPath: aPath directory: directory module: module).
  ^ (aDictionary at: 'binary' ifAbsent: [false]) == true ifTrue: [data] ifFalse: [data utf8Decoded].

"The options of the open (base.py _FLAGS): read only, and without blocking, so a FIFO with no writer or a
 device opens at once (O_NONBLOCK | O_NOCTTY on POSIX)."
PBDataFile class >> openOptions
  ^ #(#read #nonBlocking).

"The content of the file aJoined (the path checkPath:directory:module: answered for aPath, of the module aName
 whose directory is aDirectory), read by open-then-verify (base.py _read_inside, module comment): the open
 file is a regular file, really inside aDirectory, and is read from its descriptor. A ByteArray."
PBDataFile class >> readInside: aDirectory module: aName path: aPath joined: aJoined
  | file bytes |
  file := self _open: aJoined.
  [| real |
    (file stat at: 1) == true ifFalse: [
      ^ PBValidationError signal: 'read_data_file(): the path ' , (PBCodec _pyRepr: aPath) , ' of module '
        , (PBCodec _pyRepr: aName) , ' is not a regular file'].
    real := self _descriptorPathOf: file.
    real isNil
      ifFalse: [self check: real pathString inside: aDirectory path: aPath module: aName]
      ifTrue: [
        real := self _realPathAfterOpen: aPath in: aDirectory.
        self check: real inside: aDirectory path: aPath module: aName.
        (file isSameFileAs: real) ifFalse: [
          ^ PBValidationError signal: 'read_data_file(): the file ' , (PBCodec _pyRepr: aPath) , ' of module '
            , (PBCodec _pyRepr: aName) , ' changed while it was opened']].
    bytes := self _contentsOf: file]
      ensure: [file close].
  ^ bytes.

"Every byte of the open regular file anOpenFile, from offset 0 to its end (Python's f.read())."
PBDataFile class >> _contentsOf: anOpenFile
  | bytes more |
  bytes := anOpenFile readAt: 0 size: anOpenFile size.
  [more := anOpenFile readAt: bytes size size: 65536. more isEmpty] whileFalse: [bytes := bytes , more].
  ^ bytes.

"The seam of the open (base.py _open): aPath opened with openOptions, a BinaryFile."
PBDataFile class >> _open: aPath
  ^ BinaryFile open: aPath options: self openOptions.

"The seam of the descriptor's location (base.py _descriptor_path): the FileReference of the path the system
 gives for the open file anOpenFile, or nil when the platform cannot tell."
PBDataFile class >> _descriptorPathOf: anOpenFile
  ^ anOpenFile realPath.

"The seam of the fallback location (base.py _realpath_after_open): the real path of aPath in aDirectory,
 taken after the open (realPathOf:in:, the non-strict os.path.realpath of the joined path)."
PBDataFile class >> _realPathAfterOpen: aPath in: aDirectory
  ^ self realPathOf: aPath in: aDirectory.

"The registry module that asked for a data file (base.py _asking_module, R208): from aView outward through
 the calling frames, the first frame that does not run a definition named read_data_file. PBUserError when
 that is not a frame of a registry method (a view made by a reader)."
PBDataFile class >> askingModuleOf: aView
  | frame |
  frame := aView.
  [frame _running notNil and: [frame _invoked = self definitionName]] whileTrue: [frame := frame _caller].
  frame _running isNil ifTrue: [
    ^ PBUserError signal: 'read_data_file called outside a registry method: pass module: to name the registry '
      , 'module whose data file it reads'].
  ^ frame _running module.

"The real path of the data directory of the module aName in aRegistry (base.py _module_directory)."
PBDataFile class >> directoryOf: aName in: aRegistry
  | declared path real |
  ((aName isString and: [aName isSymbol not]) and: [aRegistry notNil and: [aRegistry key includes: aName]]) ifFalse: [
    ^ PBValidationError signal: 'read_data_file(): module ' , (PBCodec _pyRepr: aName) , ' is not in the registry '
      , (self _tupleRepr: (aRegistry isNil ifTrue: [#()] ifFalse: [aRegistry key]))].
  declared := aRegistry dataDirectoryOf: aName.
  declared isNil ifTrue: [
    ^ PBNotSupportedError signal: 'read_data_file(): module ' , (PBCodec _pyRepr: aName)
      , ' has no directory (its module class declares no dataDirectory)'].
  path := (declared isClassObject not and: [declared isKindOf: FileReference])
    ifTrue: [declared pathString]
    ifFalse: [declared].
  real := ((path isString and: [path isSymbol not]) and: [path notEmpty]) ifTrue: [
    [(FileReference path: path) realPath] on: FileSystemError do: [:e | e return: nil]].
  (real notNil and: [real isDirectory]) ifFalse: [
    ^ PBNotSupportedError signal: 'read_data_file(): module ' , (PBCodec _pyRepr: aName)
      , ' has no directory (its module class declares the dataDirectory ' , (PBCodec _pyRepr: declared)
      , ', which is not a directory)'].
  ^ real pathString.

"The checks of aPath that need no file (base.py _checked_path): type, NUL, absolute, and the containment of
 its real path in aDirectory (a real path). Answers the path to open."
PBDataFile class >> checkPath: aPath directory: aDirectory module: aName
  | joined |
  ((aPath isClassObject not and: [aPath isString and: [aPath isSymbol not]]) and: [aPath notEmpty]) ifFalse: [
    ^ PBValidationError signal: 'read_data_file(): the path must be a non-empty str, not ' , (PBCodec _pyRepr: aPath)].
  (aPath includes: (Character value: 0)) ifTrue: [
    ^ PBValidationError signal: 'read_data_file(): the path ' , (PBCodec _pyRepr: aPath) , ' holds a NUL character'].
  (self isAbsolute: aPath) ifTrue: [
    ^ PBValidationError signal: 'read_data_file(): the path ' , (PBCodec _pyRepr: aPath)
      , ' is absolute; a data file is named relative to its module''s directory'].
  joined := (aDirectory last = $/ ifTrue: [aDirectory] ifFalse: [aDirectory , '/']) , aPath.
  self check: (self realPathOf: aPath in: aDirectory) inside: aDirectory path: aPath module: aName.
  ^ joined.

"The real path of aPath (relative, checked) joined to aDirectory (a real path), as CPython's non-strict
 os.path.realpath answers it: FileReference >> realPath of the whole path, or, when that signals
 FileSystemError (a symbolic-link loop on the way, a component that cannot be examined), the components one by
 one: '.' and empty skipped, '..' folded lexically, any other the real path of the path so far joined with it,
 or that joined path kept unresolved when it cannot be resolved (posixpath.realpath keeps a link of a loop
 unresolved and goes on)."
PBDataFile class >> realPathOf: aPath in: aDirectory
  | resolved |
  ^ [(FileReference path: aDirectory , '/' , aPath) realPath pathString] on: FileSystemError do: [:e |
    resolved := aDirectory.
    (aPath subStrings: '/') do: [:part |
      (part isEmpty or: [part = '.']) ifFalse: [
        part = '..'
          ifTrue: [resolved := self _parentOf: resolved]
          ifFalse: [
            | candidate |
            candidate := (resolved = '/' ifTrue: [''] ifFalse: [resolved]) , '/' , part.
            resolved := [(FileReference path: candidate) realPath pathString]
              on: FileSystemError do: [:f | f return: candidate]]]].
    e return: resolved].

"The lexical parent of the absolute path aPath ('/' for '/')."
PBDataFile class >> _parentOf: aPath
  | i |
  i := aPath size.
  [i > 1 and: [(aPath at: i) ~= $/]] whileTrue: [i := i - 1].
  ^ i <= 1 ifTrue: ['/'] ifFalse: [aPath copyFrom: 1 to: i - 1].

"Whether aPath is absolute on some platform: a POSIX or Windows root (/x, \x, a UNC path \\host\share) or a
 drive (C:x, C:\x: ntpath.splitdrive takes any first character before a colon)."
PBDataFile class >> isAbsolute: aPath
  (aPath first = $/ or: [aPath first = $\]) ifTrue: [^ true].
  ^ aPath size >= 2 and: [(aPath at: 2) = $:].

"PBValidationError unless aRealPath is aDirectory or inside it (base.py _check_inside; both real paths). A
 path that is not absolute cannot be compared with the directory and is not inside (os.path.commonpath's
 ValueError)."
PBDataFile class >> check: aRealPath inside: aDirectory path: aPath module: aName
  | prefix |
  prefix := aDirectory last = $/ ifTrue: [aDirectory] ifFalse: [aDirectory , '/'].
  ((aRealPath notEmpty and: [aRealPath first = $/]) and: [aRealPath = aDirectory or: [aRealPath beginsWith: prefix]])
    ifTrue: [^ self].
  ^ PBValidationError signal: 'read_data_file(): the path ' , (PBCodec _pyRepr: aPath)
    , ' leaves the directory of module ' , (PBCodec _pyRepr: aName) , ' (' , aDirectory , ')'.

"Python's repr of the tuple of anArray's names (a registry key)."
PBDataFile class >> _tupleRepr: anArray
  ^ '(' , (', ' join: (anArray collect: [:each | PBCodec _pyRepr: each]))
    , (anArray size = 1 ifTrue: [',)'] ifFalse: [')']).
