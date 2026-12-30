"EXPECT: ok 26"
"The cluster mode of registry_install_concurrency.st (phase 5, Task 7), split from it in the fix wave (final review
 F4: the one file ran 276 s alone, over the 250 s a file may take): every per-mode row over node n0 of a three-node
 in-process cluster (its concurrent commits on n1), then the two-node rows. The rows are _install_concurrency.st's;
 the comment of registry_install_concurrency.st describes them."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_install_concurrency'.

| c |
c := Check new.
InstallConcurrencyRows modes: #('cluster') check: c.
c report displayNl.
