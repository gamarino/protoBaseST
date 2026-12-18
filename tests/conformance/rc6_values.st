"EXPECT: rc6 values ok"
"The value sections of the rc6 manifest (proto_db 2.0.0rc6), checked by the runners of the rc4 edition under
 Vectors edition: 'rc6' (the runners are imported, never copied: each one reads Vectors manifest, which the
 edition selects):
   values.st                  values, values_decode_only, values_read_not_rewritten (75, 6 and 3 vectors: the
                              ids unknown and novalue are the value kinds UNKNOWN and NO_VALUE, which decode
                              and re-encode to the same bytes)
   values_depth.st            values_depth
   invalid_value.st           the invalid vectors of layer 'value' (the five of D83 among them: a body other
                              than 0, inside a list, a tuple, as a map key or value: PBCorruptionError)
   order.st, hashes.st        order, hashes and atom_hashes (the sections are unchanged in count: the new ranks
                              have no vector; tests/unit/absence_values.st pins them)
   tokens.st                  exact_tokens, atom_tokens
 Each runner prints its own line; a failure is counted by VectorRun, and this file fails when any run did."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.
Import from: 'values'.
Import from: 'values_depth'.
Import from: 'invalid_value'.
Import from: 'order'.
Import from: 'hashes'.
Import from: 'tokens'.
VectorRun totalFailures = 0
  ifTrue: ['rc6 values ok' displayNl]
  ifFalse: [('FAILED ' , VectorRun totalFailures printString , ' vector(s) over the rc6 value sections') displayNl. Smalltalk exit: 1]
