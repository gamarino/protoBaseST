"EXPECT: ok 55"
"The standalone and group modes since the fix wave (final review F4: the file ran 276 s alone, over the 250 s a
 file may take): the cluster mode is registry_install_concurrency_cluster.st, and every row is in
 _install_concurrency.st."
"Concurrent installs of registry modules and the add-if-absent merges of the reserved registry roots (phase 5,
 Task 7; decision P5-28; precondition rule R37: the reserved roots keep their merge, outside the read set).
 Ported from proto_db v2.0.0rc6 tests/unit/test_registry_roots.py (the concurrent rows),
 tests/concurrency/test_registry_install_concurrency.py, test_precondition_roots.py::
 test_reserved_roots_keep_their_merge, test_dbobject_parents.py (a cluster node) and test_registry_database.py
 (the commit compiles every declaration it needs before its lock step), over the Smalltalk versions of rc6's
 fixture modules (tests/fixtures/modules/reg_fixtures.st).

 Every row runs in three modes: standalone (PBObjectSpace); group (InstallGroupSpace, _group_mode.st: a filler
 commit first in every round, so each commit is built under the root on a root its pre-pass never read, and the
 merge runs there); cluster (n0 of a three-node in-process cluster, CommitKit of _cluster_commit.st; the
 concurrent commit of each row runs on n1, so n0's round merges on a root another node built, under its write
 permission with the space root held). The rows over two storage instances of one directory and over a second
 space with another module directory run in the standalone and group modes (the cluster mode's nodes are its
 second instances). Each check labelled with an rc6 test function's name is the assertion of that function, then
 the mode in brackets. The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under
 ../interop/out; it is left for the caller."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_install_concurrency'.

| c |
c := Check new.
InstallConcurrencyRows modes: #('standalone' 'group') check: c.
c report displayNl.
