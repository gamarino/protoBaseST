"EXPECT: lesson ok (2 checks)"
"A test whose checks print their failures (tests/unit/_check.st 'FAIL <label>', examples/tutorial/_lesson.st
 'FAIL - <label>') and whose last line then differs from its EXPECT: the runner must show the failed check."
'ok - the first check' displayNl.
'FAIL - the second check: expected true, got false' displayNl.
'lesson FAILED (1 of 2 checks)' displayNl.
