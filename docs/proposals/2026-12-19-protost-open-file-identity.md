# Request to protoST: the identity of an open file

> **Filed by protoBaseST.** This is the request protoBaseST files with protoST, copied verbatim from part (c)
> of the phase-2 plan amendment (2026-12-19). `proto_db` (v2.0.0rc6, `proto_db/modules/base.py`) is the
> reference: protoBaseST ports its behaviour and asks protoST only for what that port needs.

**Status:** a request from protoBaseST, 2026-12-19, for the maintainer to file in protoST (protoBaseST's spec,
section 4: a protoST change is filed as an issue with a reproduction and waits for the maintainer). protoBaseST
ships no workaround meanwhile: the operation that needs it refuses (decision P2-4).

**Delivered:** protoST 0.18.0 (`BinaryFile >> stat`, `realPath`, `isSameFileAs:` and the open option
`#nonBlocking`, with protoIO 0.8.0). protoBaseST reads data files with them since phase 4, Task 21 (floor
protoST 0.19.0 when it was written, 0.19.3 now; decisions P4-99, P5-50); the refusal of P2-4 is retired.

## What protoBaseST needs, in one paragraph

To read a file whose path it has checked, and be sure that the file it reads is the one the check allowed, a
program must ask the **open descriptor**, not the path: what kind of file it is, where it really is, and whether a
path names the same file. protoST can ask a path all of this (`FileReference >> realPath`, `stat`) and can ask an
open `BinaryFile` its `size` and `linkCount` from the descriptor, but not its type, its real path or its identity.
It also cannot open a file without blocking, so opening a FIFO waits for a writer before any check runs.

## The requested additions

All on `BinaryFile` (`lib/kernel/binfile.st`), whose `size` and `linkCount` already read the descriptor; the system
calls belong in protoIO's `file` layer.

1. **`#nonBlocking`, an option of `BinaryFile class >> open:options:`.** On POSIX the open adds `O_NONBLOCK` and
   `O_NOCTTY`: opening a FIFO with no writer, or a device, answers at once, and a terminal never becomes the
   controlling terminal. A regular file read afterwards behaves as now (`O_NONBLOCK` has no effect on it). On
   Windows the option is accepted and changes nothing. A directory opens where the system allows it (POSIX
   `O_RDONLY`) and is told by `stat`; where the system refuses (Windows), `FileSystemError` as today.
2. **`BinaryFile >> stat`**, the Array `FileReference >> stat` answers, `#(isFile isDirectory size modificationMillis
   readable writable linkCount)`, read with `fstat` (Windows: `GetFileInformationByHandle`) from the open
   descriptor. `isFile` is true for a regular file only (`S_ISREG`): a FIFO, a socket, a device and a directory
   answer false.
3. **`BinaryFile >> realPath`**, a `FileReference` with the absolute path the system gives for the open descriptor:
   Linux `readlink("/proc/self/fd/<fd>")`, macOS `fcntl(fd, F_GETPATH)`, Windows `GetFinalPathNameByHandleW`
   (without the `\\?\` prefix). It answers **nil** when the platform has no such query or the query fails (no
   `/proc` mounted, an error from `fcntl`): the caller then uses item 4. It never answers a path it did not get from
   the descriptor. What the system says is answered as it says it, including Linux's `" (deleted)"` suffix for a file
   whose last name was removed.
4. **`BinaryFile >> isSameFileAs: aPathOrFileReference`**, true when `stat` of the path (following symbolic links)
   names the same file as the open descriptor: same device and inode on POSIX, same volume serial number and file
   index on Windows; false when the path cannot be stat'ed. It is the fallback where item 3 answers nil (Python's
   `os.path.samestat`).

**Errors.** As the rest of `BinaryFile`: `FileDoesNotExist`, `FileSystemError` (with the path and the system's
reason) for the system; `Error` "BinaryFile is closed" after `close`; `Error` naming the selector for a wrong
argument. `realPath` and `isSameFileAs:` answer nil and false where the platform cannot tell, and signal nothing for
that. Each primitive leaves the collector's quorum while it is in the system, as `__binFileSize:` does.

## Why protoBaseST needs it

`proto_db`, the Python library protoBaseST ports, has a module `base` whose one method, `read_data_file`, reads a
data file that a registry module ships (a view, a template), named relative to the module's directory and refused
when it leaves that directory, also through a symbolic link (rulings R206-R209). Its review I2 found that checking
the path and then opening it is a race: a component swapped between the check and the open escapes the directory.
`proto_db` 2.0.0rc6 closes it in `proto_db/modules/base.py:153-200`: open with `O_RDONLY | O_NONBLOCK | O_NOCTTY`
(so a FIFO cannot hang the open), `fstat` must say `S_ISREG`, the real path is read from the descriptor
(`/proc/self/fd` on Linux, `F_GETPATH` on macOS) and checked again against the directory, or, elsewhere, `realpath`
after the open accepted only when `samestat` says it names the file opened; then the content is read from that
descriptor. Items 1 to 4 are exactly those calls.

protoBaseST will not ship a check that depends on timing (its no-debt rule). The Linux-only route available today,
the `realPath` of `/proc/self/fd/<n>` with an `IOStream`'s descriptor, is not used: `FileReference >> readStream`
opens without `O_NONBLOCK`, so a FIFO hangs the open before any check; there is no macOS form and no identity
fallback; and it relies on resolving a magic link as a path. Until the additions ship, protoBaseST's
`read_data_file` makes the path checks and then refuses with `PBNotSupportedError` naming this request.

## A test sketch (protoST)

```smalltalk
| dir f link fifo r |
dir := (FileSystem temp / ('openid-' , Smalltalk pid printString)) ensureCreateDirectory; yourself.
(dir / 'a.txt') contents: 'alpha'.
f := BinaryFile open: dir / 'a.txt' options: #(#read #nonBlocking).
self assert: (f stat at: 1).                                        "a regular file"
self assert: f realPath = (dir / 'a.txt') realPath.                 "Linux and macOS; nil allowed elsewhere"
self assert: (f isSameFileAs: dir / 'a.txt').
(dir / 'a.txt') renameTo: 'b.txt'.                                   "the path moves; the descriptor does not"
self assert: (f realPath isNil or: [f realPath = (dir / 'b.txt') realPath]).
self assert: (f isSameFileAs: dir / 'b.txt').
(dir / 'a.txt') contents: 'other'.                                   "another file now has the old name"
self deny: (f isSameFileAs: dir / 'a.txt').
self assert: (f readAt: 0 size: f size) asString = 'alpha'.
f close.
self should: [f stat] raise: Error.                                  "'BinaryFile is closed'"
OSProcess run: 'mkfifo' arguments: { (dir / 'p') pathString }.
r := BinaryFile open: dir / 'p' options: #(#read #nonBlocking).      "answers at once: no writer needed"
self deny: (r stat at: 1).                                           "a FIFO is not a regular file"
r close.
r := BinaryFile open: dir options: #(#read #nonBlocking).            "POSIX: a directory opens"
self assert: (r stat at: 2).
r close.
self deny: ((BinaryFile open: dir / 'b.txt' options: #(#read)) isSameFileAs: dir / 'missing').
dir deleteAll.
```

Platform rows: on Linux with `/proc` unmounted (a container), `realPath` answers nil and `isSameFileAs:` still
answers; on macOS `realPath` comes from `F_GETPATH`; on Windows the FIFO and directory rows do not apply.

## What changes in protoBaseST when it ships

A protoBaseST release raises its protoST floor to the version that has the additions, replaces the refusal in
`PBDataFile` with Python's open-then-verify read, and ports the `test_base_module.py` rows deferred as `protost-fd`
in `tests/unit/registry_checklist.tsv`.
