"EXPECT: ok 32"
"The registry module base and its definition read_data_file (plan phase 2, Task 10; proto_db v2.0.0rc6
 proto_db/modules/base.py, rulings R204-R209; rc6 tests/unit/test_base_module.py, whose rows in
 registry_checklist.tsv name the checks below; decision P2-4).

 base ships in the library (src/protobase/modules/base.st): PBBaseModule declares the module base, with no
 dependencies and one extension of the registry name base, whose one definition is read_data_file. The
 definition finds the asking module (the module of the registry method that sent it, skipping overrides of
 read_data_file that pass the request on, R208), checks the path with proto_db's texts (base.py:123-150),
 and then reads the file by open-then-verify (base.py:153-200, phase 4 Task 21): it opens it with
 #(#read #nonBlocking), so a FIFO cannot hold up the open, refuses an open file that is not a regular file,
 checks the open file's real location (BinaryFile >> realPath) against the module's directory again, and
 reads from that descriptor. A missing file, or one the system cannot open, raises the open's error
 unchanged (FileDoesNotExist, FileSystemError), as proto_db raises the OSError of os.open. A swap between the
 check and the open, and the fallback location, are tested through the seams in base_module_swap.st.

 The tree is Python's fixture tree, built under mktemp -d: pkg/ (the module reg9_files, its data files and
 symbolic links to outside/, a link inside, a FIFO), theme/ (the module reg9_theme, which overrides
 read_data_file and passes the request on) and outside/. As the Python test writes reg9_files.py into pkg/,
 this one writes the module classes into pkg/reg9_files.st and theme/reg9_theme.st, each naming its own
 directory as its dataDirectory, and imports them. The symbolic links and the FIFO are made with ln -s and
 mkfifo through OSProcess (protoST has no call that creates either). The refusal texts of the path checks
 were recorded from rc6's base._checked_path in its venv (tests/interop/env_rc6.sh).

 Nothing in phase 2 writes __currentModules (installing is phase 5), so the snapshots whose versions list
 the modules are built by their private initialiser over in-memory PBDatabaseRoots, as object_view.st does;
 view: and the views' sends are the public protocol under test."
Import from: 'protobase'.
Import from: '_check'.

| c errorOf sh tree pkg theme outside realPkg filesSource themeSource files themeMod t modules roots tmp
  space db snapOf leavesText plain themed thing named nobody view themedView absolute leaves d lf helloText openErrorOf
  notRegular |
c := Check new.
"The value of aBlock, or the class and text of the PBDBError it signals."
errorOf := [:aBlock | [aBlock value] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
"The class of the error of the open that aBlock signals (proto_db raises the OSError of os.open unchanged)."
openErrorOf := [:aBlock | [aBlock value. 'no error'] on: FileSystemError do: [:e | e class name asString]].
sh := [:command :arguments | (OSProcess run: command arguments: arguments) exitCode = 0].
lf := String with: Character lf.
helloText := 'hello ' , (String with: (Character value: 233)) , lf.

"--- the tree, under mktemp -d ---"
tree := OSProcess command: 'mktemp -d'.
"The whole body runs inside ensure:, so the tree is removed however the run ends (the role of trap ... EXIT)."
[pkg := tree , '/pkg'.
theme := tree , '/theme'.
outside := tree , '/outside'.
{ pkg , '/data/sub'. theme , '/data'. outside } do: [:each | (FileReference path: each) ensureCreateDirectory].
(FileReference path: pkg , '/data/hello.txt') contents: helloText.
(FileReference path: pkg , '/data/sub/deep.txt') contents: 'deep'.
(FileReference path: theme , '/data/hello.txt') contents: 'the theme''s own file'.
(FileReference path: outside , '/secret.txt') contents: 'secret'.
c that: 'the links and the FIFO of the tree are made'
  is: { sh value: 'ln' value: { '-s'. outside , '/secret.txt'. pkg , '/data/escape.txt' }.
        sh value: 'ln' value: { '-s'. outside. pkg , '/data/escape_dir' }.
        sh value: 'ln' value: { '-s'. pkg , '/data/hello.txt'. pkg , '/data/inner.txt' }.
        sh value: 'mkfifo' value: { pkg , '/data/fifo' }.
        sh value: 'ln' value: { '-s'. 'loopb'. pkg , '/data/loopa' }.
        sh value: 'ln' value: { '-s'. 'loopa'. pkg , '/data/loopb' }.
        sh value: 'ln' value: { '-s'. 'self'. pkg , '/data/self' } }
  equals: #(true true true true true true true).
realPkg := (FileReference path: pkg) realPath pathString.

"The modules, written into the tree (proto_db's test writes reg9_files.py and reg9_theme.py there).
 reg9_nodir declares a dataDirectory that is a file."
filesSource := 'PBModule subclass: #Reg9FilesModule.
Reg9FilesModule class >> moduleName ^ ''reg9_files''.
Reg9FilesModule class >> dataDirectory ^ ''' , pkg , '''.
Reg9FilesModule class >> extensions ^ { Reg9FilesThing. Reg9FilesNamed }.
PBExtension subclass: #Reg9FilesThing.
Reg9FilesThing class >> extends ^ ''reg9.Thing''.
Reg9FilesThing class >> parents ^ #(''reg9.Named'').
Reg9FilesThing class >> hello ^ [:this | this read_data_file: ''data/hello.txt''].
Reg9FilesThing class >> hello_binary ^ [:this | this read_data_file: ''data/hello.txt'' binary: true].
Reg9FilesThing class >> fetch ^ [:this :path | this read_data_file: path].
Reg9FilesThing class >> via_helper ^ [:this | Reg9Helper helloOf: this].
Reg9FilesThing class >> super_reads ^ [:this | this inherited read_data_file: ''data/hello.txt''].
Reg9FilesThing class >> me ^ [:this | this].
PBExtension subclass: #Reg9FilesNamed.
Reg9FilesNamed class >> extends ^ ''reg9.Named''.
Reg9FilesNamed class >> label ^ ''named''.
Object subclass: #Reg9Helper.
Reg9Helper class >> helloOf: aView ^ aView read_data_file: ''data/hello.txt''.
PBModule subclass: #Reg9NodirModule.
Reg9NodirModule class >> moduleName ^ ''reg9_nodir''.
Reg9NodirModule class >> dataDirectory ^ ''' , pkg , '/data/hello.txt''.
Reg9NodirModule class >> extensions ^ { Reg9NodirThing }.
PBExtension subclass: #Reg9NodirThing.
Reg9NodirThing class >> extends ^ ''reg9.Nodir''.
Reg9NodirThing class >> hello ^ [:this | this read_data_file: ''data/hello.txt''].
'.
themeSource := 'PBModule subclass: #Reg9ThemeModule.
Reg9ThemeModule class >> moduleName ^ ''reg9_theme''.
Reg9ThemeModule class >> depends ^ #(''reg9_files'').
Reg9ThemeModule class >> dataDirectory ^ ''' , theme , '''.
Reg9ThemeModule class >> extensions ^ { Reg9ThemeThing }.
PBExtension subclass: #Reg9ThemeThing.
Reg9ThemeThing class >> extends ^ ''reg9.Thing''.
"The override passes the request on (module: nil keeps the asking module, R208) and marks the answer, as
 proto_db''s _THEME does."
Reg9ThemeThing class >> read_data_file
  ^ [:this :path :keywords |
    ''themed:'' , (this inherited read_data_file: path module: (keywords at: ''module'' ifAbsent: [nil])
      binary: (keywords at: ''binary'' ifAbsent: [false]))].
'.
(FileReference path: pkg , '/reg9_files.st') contents: filesSource.
(FileReference path: theme , '/reg9_theme.st') contents: themeSource.
files := Import from: pkg , '/reg9_files'.
themeMod := Import from: theme , '/reg9_theme'.

"--- the snapshots: plain lists base, reg9_files and reg9_nodir; themed adds reg9_theme ---"
t := [:items | PBTuple withAll: items].
modules := [:pairs | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (t value: pairs) })].
roots := [:list | PBDictionary new setAt: '__currentModules' value: (modules value: list)].
tmp := FileReference path: tree , '/space'.
tmp ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString)
  modules: { PBBaseModule. files Reg9FilesModule. files Reg9NodirModule. themeMod Reg9ThemeModule }.
db := space newDatabase: 'db'.
snapOf := [:names | PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: (names collect: [:each |
      t value: { each. t value: (each = 'reg9_theme' ifTrue: [#('reg9_files')] ifFalse: [#()]) }]))
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db].
plain := snapOf value: #('base' 'reg9_files' 'reg9_nodir').
themed := snapOf value: #('base' 'reg9_files' 'reg9_nodir' 'reg9_theme').
thing := PBObject withAll: #() parents: { 'reg9.Thing' }.
named := PBObject withAll: #() parents: { 'reg9.Named' }.
nobody := PBObject withAll: #() parents: { 'reg9.Nobody' }.
view := plain view: thing.
themedView := themed view: thing.

"The refusal of an open file that is not a regular file (base.py:180-182)."
notRegular := [:path | 'PBValidationError: read_data_file(): the path ' , (PBCodec repr: path)
  , ' of module ''reg9_files'' is not a regular file'].
absolute := [:path | 'PBValidationError: read_data_file(): the path ' , (PBCodec repr: path)
  , ' is absolute; a data file is named relative to its module''s directory'].
leavesText := [:path | 'read_data_file(): the path ' , (PBCodec repr: path)
  , ' leaves the directory of module ''reg9_files'' (' , realPkg , ')'].
leaves := [:path | 'PBValidationError: ' , (leavesText value: path)].

"=== the module base ==============================================================="

d := PBModuleDirectory image declarationNamed: 'base'.
c that: 'the image declares base: no dependencies, one extension of base, one definition read_data_file'
  is: { d name. d depends. d extensions size. d extensions first registryName. d extensions first parents.
        (d extensions first definitions collect: [:each | each key -> each value kind]). d dataDirectory. d source }
  equals: { 'base'. #(). 1. 'base'. #(). { 'read_data_file' -> #method }. nil. 'PBBaseModule' }.
c that: 'the method block of read_data_file takes the receiver, the path and the keywords'
  is: d extensions first definitions first value value block numArgs equals: 3.
c that: 'every registry name ends with base'
  is: (#('reg9.Thing' 'reg9.Named' 'reg9.Nobody' 'base') collect: [:each | plain registry parentsOf: each])
  equals: { #('reg9.Named' 'base'). #('base'). #('base'). #() }.
c that: 'read_data_file of base is found from any registry name, base last and once'
  is: ({ thing. named. nobody } collect: [:each | | v |
    v := plain view: each.
    { v linearization last. (v linearization select: [:node | node = 'base']) size. v includes: 'read_data_file'.
      (v resolve: 'read_data_file') module } ])
  equals: { { 'base'. 1. true. 'base' }. { 'base'. 1. true. 'base' }. { 'base'. 1. true. 'base' } }.

"=== overrides, inherited and the asking module (R208) =============================="

c that: 'a module definition shadows base and supers to it'
  is: { (themedView resolve: 'read_data_file') module. themedView hello }
  equals: { 'reg9_theme'. 'themed:' , helloText }.
c that: 'a module overrides read_data_file and supers; base reads for the module that asked, or the one named'
  is: { themedView hello. themedView fetch: 'data/sub/deep.txt'. themedView read_data_file: 'data/hello.txt' module: 'reg9_theme' }
  equals: { 'themed:' , helloText. 'themed:deep'. 'themed:the theme''s own file' }.
c that: 'super from a module method reaches base'
  is: { (view resolve: 'read_data_file') module. errorOf value: [view super_reads] }
  equals: { 'base'. helloText }.
c that: 'read_data_file needs a registry method or an explicit module (except via_helper: deviations.md, the module base)'
  is: { errorOf value: [view read_data_file: 'data/hello.txt'].
        errorOf value: [view read_data_file: 'data/hello.txt' module: nil].
        errorOf value: [PBDataFile read: 'data/hello.txt' for: view keywords: Dictionary new].
        errorOf value: [view read_data_file: 'data/hello.txt' module: 'reg9_theme'].
        errorOf value: [view read_data_file: 'data/hello.txt' module: ''].
        errorOf value: [view read_data_file: 'data/hello.txt' module: 7].
        errorOf value: [view read_data_file: 'data/sub/deep.txt' module: 'reg9_files'] }
  equals: { 'PBUserError: read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads'.
            'PBUserError: read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads'.
            'PBUserError: read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads'.
            'PBValidationError: read_data_file(): module ''reg9_theme'' is not in the registry (''base'', ''reg9_files'', ''reg9_nodir'')'.
            'PBValidationError: read_data_file(): module '''' is not in the registry (''base'', ''reg9_files'', ''reg9_nodir'')'.
            'PBValidationError: read_data_file(): module 7 is not in the registry (''base'', ''reg9_files'', ''reg9_nodir'')'.
            'deep' }.
c that: 'a helper a registry method calls during the method asks as that method (deviation: no thisContext)'
  is: (errorOf value: [view via_helper]) equals: helloText.
c that: 'a keyword read_data_file does not take is refused'
  is: (errorOf value: [view read_data_file: 'data/hello.txt' mode: 'r'])
  equals: 'PBValidationError: read_data_file() got an unexpected keyword argument ''mode'''.
c that: 'a module whose class declares no dataDirectory has no directory'
  is: (errorOf value: [view read_data_file: 'data/hello.txt' module: 'base'])
  equals: 'PBNotSupportedError: read_data_file(): module ''base'' has no directory (its module class declares no dataDirectory)'.
c that: 'a module whose dataDirectory is not a directory has no directory'
  is: (errorOf value: [(plain view: (PBObject withAll: #() parents: { 'reg9.Nodir' })) hello])
  equals: 'PBNotSupportedError: read_data_file(): module ''reg9_nodir'' has no directory (its module class declares the dataDirectory '
    , (PBCodec repr: pkg , '/data/hello.txt') , ', which is not a directory)'.

"=== the path checks (base.py:123-150; texts recorded from rc6's _checked_path) ====="

c that: 'read_data_file refuses a path that is not a relative text path'
  is: ({ ''. 'data/' , (String with: (Character value: 0)) , 'hello.txt'. 'data/hello.txt' utf8Encoded. 7. ('data/hello.txt' asSymbol) }
    collect: [:path | errorOf value: [view fetch: path]])
  equals: { 'PBValidationError: read_data_file(): the path must be a non-empty str, not '''''.
            'PBValidationError: read_data_file(): the path ''data/\x00hello.txt'' holds a NUL character'.
            'PBValidationError: read_data_file(): the path must be a non-empty str, not b''data/hello.txt'''.
            'PBValidationError: read_data_file(): the path must be a non-empty str, not 7'.
            'PBValidationError: read_data_file(): the path must be a non-empty str, not ' , (PBCodec _pyRepr: ('data/hello.txt' asSymbol)) }.
c that: 'read_data_file refuses an absolute path'
  is: ({ pkg , '/data/hello.txt'. outside , '/secret.txt' } collect: [:path | errorOf value: [view fetch: path]])
  equals: { absolute value: pkg , '/data/hello.txt'. absolute value: outside , '/secret.txt' }.
c that: 'root-relative and drive paths are absolute'
  is: ({ '\Windows\x.txt'. '/etc/passwd'. 'C:x.txt'. 'C:\x.txt'. '\\host\share\x'. 'a:b' } collect: [:path | errorOf value: [view fetch: path]])
  equals: { 'PBValidationError: read_data_file(): the path ''\\Windows\\x.txt'' is absolute; a data file is named relative to its module''s directory'.
            'PBValidationError: read_data_file(): the path ''/etc/passwd'' is absolute; a data file is named relative to its module''s directory'.
            'PBValidationError: read_data_file(): the path ''C:x.txt'' is absolute; a data file is named relative to its module''s directory'.
            'PBValidationError: read_data_file(): the path ''C:\\x.txt'' is absolute; a data file is named relative to its module''s directory'.
            'PBValidationError: read_data_file(): the path ''\\\\host\\share\\x'' is absolute; a data file is named relative to its module''s directory'.
            'PBValidationError: read_data_file(): the path ''a:b'' is absolute; a data file is named relative to its module''s directory' }.
c that: 'read_data_file refuses a path that leaves the module directory'
  is: (#('../reg9_files.st/../../outside/secret.txt' '../outside/secret.txt' 'data/../../outside/secret.txt'
         'data/escape.txt' 'data/escape_dir/secret.txt' 'nothere/../../outside/secret.txt')
    collect: [:path | errorOf value: [view fetch: path]])
  equals: (#('../reg9_files.st/../../outside/secret.txt' '../outside/secret.txt' 'data/../../outside/secret.txt'
         'data/escape.txt' 'data/escape_dir/secret.txt' 'nothere/../../outside/secret.txt') collect: [:path | leaves value: path]).
c that: 'the leaves refusal names the asking module through an override'
  is: (errorOf value: [themedView fetch: 'data/escape.txt'])
  equals: (leaves value: 'data/escape.txt').
c that: 'read_data_file default reads the file'
  is: { view hello. view hello isString. view hello_binary. view fetch: 'data/sub/deep.txt'.
        view fetch: 'data/sub/../hello.txt'. view fetch: 'data/inner.txt'.
        view read_data_file: 'data/sub/deep.txt' module: 'reg9_files' }
  equals: { helloText. true. helloText utf8Encoded. 'deep'. helloText. helloText. 'deep' }.
c that: 'read_data_file refuses what is not a regular file'
  is: { errorOf value: [view fetch: 'data/fifo']. errorOf value: [view fetch: 'data/sub']. errorOf value: [view fetch: 'data'] }
  equals: { notRegular value: 'data/fifo'. notRegular value: 'data/sub'. notRegular value: 'data' }.
c that: 'a missing data file raises'
  is: (#('data/none.txt' 'nothere/../data/hello.txt' 'data/a:b') collect: [:path | openErrorOf value: [view fetch: path]])
  equals: #('FileDoesNotExist' 'FileDoesNotExist' 'FileDoesNotExist').
c that: 'the registry is checked before the path, and the asking module before the registry'
  is: { errorOf value: [view read_data_file: '' module: 'reg9_theme']. errorOf value: [view read_data_file: ''] }
  equals: { 'PBValidationError: read_data_file(): module ''reg9_theme'' is not in the registry (''base'', ''reg9_files'', ''reg9_nodir'')'.
            'PBUserError: read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads' }.
c that: 'binary: answers the bytes, through an override too, and changes no check'
  is: { view read_data_file: 'data/hello.txt' module: 'reg9_files' binary: true.
        errorOf value: [view read_data_file: 'data/fifo' module: 'reg9_files' binary: true].
        errorOf value: [themedView read_data_file: 'data/sub/deep.txt' module: 'reg9_files' binary: false] }
  equals: { helloText utf8Encoded. notRegular value: 'data/fifo'. 'themed:deep' }.
c that: 'the refused FIFO was opened without blocking and read nothing: it is still a FIFO and the tree is unchanged'
  is: { (FileReference path: pkg , '/data/fifo') isFile. (FileReference path: pkg , '/data/fifo') exists.
        (FileReference path: outside , '/secret.txt') contents }
  equals: { false. true. 'secret' }.

"=== the frame: a view a method runs on knows the view it was called from ==========="

c that: 'a method''s receiver is a frame whose caller is the view the message was sent to'
  is: { view _invoked. view _caller. (view at: 'hello') receiver _invoked. (view at: 'hello') receiver _caller == view }
  equals: { nil. nil. 'hello'. true }.
c that: 'a frame does not change view equality'
  is: (view at: 'hello') receiver = (view at: 'hello') receiver equals: true.

"=== a receiver that has left its method (fix round 1, I2) ========================="

c that: 'an escaped receiver asks as no method once its method has returned'
  is: { errorOf value: [view me read_data_file: 'data/hello.txt'].
        errorOf value: [(view at: 'hello') receiver read_data_file: 'data/hello.txt'].
        errorOf value: [view me read_data_file: 'data/hello.txt' module: 'reg9_files'].
        ((errorOf value: [view me inherited]) includesSubstring: 'ran a method that has returned') }
  equals: { 'PBUserError: read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads'.
            'PBUserError: read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads'.
            helloText.
            true }.
c that: 'an escaped bound method runs its method afresh each time it is called'
  is: { errorOf value: [(view at: 'hello') value].
        errorOf value: [(view at: 'read_data_file') value: 'data/hello.txt'].
        errorOf value: [(view at: 'hello') receiver fetch: 'data/sub/deep.txt'] }
  equals: { helloText.
            'PBUserError: read_data_file called outside a registry method: pass module: to name the registry module whose data file it reads'.
            'deep' }.
c that: 'a containment check that cannot compare refuses'
  is: (errorOf value: [PBDataFile check: 'relative/x.txt' inside: '/some/module/dir' path: 'x.txt' module: 'm'])
  equals: 'PBValidationError: read_data_file(): the path ''x.txt'' leaves the directory of module ''m'' (/some/module/dir)'.
c that: 'a view of a version that lists no module has no registry current'
  is: (errorOf value: [PBDataFile read: 'data/hello.txt' for: ((db snapshotAt: db history first) view: thing)
    keywords: (Dictionary new at: 'module' put: 'reg9_files'; yourself)])
  equals: 'PBUserError: read_data_file() called with no registry current'.
"Python's non-strict realpath keeps a link of a loop unresolved and goes on (recorded from rc6's venv):
 data/loopa -> pkg/data/loopa, data/loopa/../../../outside/secret.txt -> <tree>/outside/secret.txt. A path
 that passes the check then fails at the open with the system's error (ELOOP), raised unchanged."
c that: 'a symbolic link loop is kept unresolved, as non-strict realpath does'
  is: ((#('data/loopa' 'data/loopa/x' 'data/self/x' 'data/loopa/../hello.txt')
    collect: [:path | openErrorOf value: [view fetch: path]])
      copyWith: (errorOf value: [view fetch: 'data/loopa/../../../outside/secret.txt']))
  equals: { 'FileSystemError'. 'FileSystemError'. 'FileSystemError'. 'FileSystemError'.
            leaves value: 'data/loopa/../../../outside/secret.txt' }.

space close]
  ensure: [(FileReference path: tree) deleteAll].
c that: 'the tree is removed' is: (FileReference path: tree) exists equals: false.

c report displayNl.
