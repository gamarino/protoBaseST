"_expected_differences.st: where protoBaseST differs from the manifest on purpose (a helper).

Tracked data, never only in a workspace: the table of Task 8 in the plan
(docs/superpowers/plans/2026-11-10-protobasest-prototype.md) with the stages
each difference shows in. Every entry is:

  section  id  stages  reason  removedBy  [editions]

editions (optional) is an Array of the vector editions ('rc4', 'rc6') the entry applies to; an entry
without it applies to both, so each edition's runner demands exactly its own differences.

stages is an Array of { stage. error class name }: the class name is nil when the stage
fails by a mismatch (no error), else the PBDBError class it signals; both must match.

section is the manifest section ('values', 'values_decode_only',
'values_read_not_rewritten', 'invalid', 'order', 'hashes', 'exact_tokens',
'database', whose ids are record offsets; 'database_contents', whose ids are the
items of database_contents.st; the
key runners name a value 'kind body', as _keyvectors.st does). stages are the checks of the vector
that fail, exactly (a vector that fails a stage or an error class not listed, or passes a listed
one, is a FAIL of the runner, so the list cannot go stale):

  decode     the decoded value does not describe as the manifest's value
  encode     the manifest's value does not encode to the vector's bytes
  reencode   the decoded value does not re-encode to the canonical file
  refuse     the decoded value is re-encoded instead of refused (PBValidationError)
  accepted   an invalid vector is accepted instead of refused
  refusal    an invalid vector is refused with the wrong class (listed only while
             the class that refuses it correctly does not exist yet)
  order      (order.st) the value does not order after every earlier one
  hash       (hashes.st) the value's hash key is not the listed one
  token      (tokens.st) the value's exact token is not the listed one
  describe   (database_contents.st) the description of a part of the database is not
             the manifest's contents

removedBy is a plan task, or 'permanent, rc6 reads versions 5 to 8' (an rc4 vector that names a version
rc6 reads), or 'permanent, design 4.3' (the design spec, section
4.3: no time-zone database)."

Object subclass: #ExpectedDifferences.

ExpectedDifferences class >> all
  ^ {
    { 'values_decode_only'. 'datetime-zone-format3'. #(#('decode' nil) #('reencode' 'PBValidationError')).
      'decodes to a PBLegacyZoneDateTime (wall clock), not the instant; re-encoding it is PBValidationError: the instant needs a tz database'.
      'permanent, design 4.3' }.
    { 'values_read_not_rewritten'. 'map-zone-key-format3'. #(#('decode' nil)).
      're-encoding is refused, as listed; the decoded keys are the format-3 wall clocks, not instants'.
      'permanent, design 4.3' }.
    { 'invalid'. 'value-instant-wall-out-of-range'. #(#('accepted' nil)).
      'accepted and presented in UTC: the wall-clock range needs the zone''s rules; the format spec (Known gaps) lets a reader without a database present the instant in UTC'.
      'permanent, design 4.3' }.
    { 'invalid'. 'root-version-6'. #(#('accepted' nil)).
      'rc4''s vector of an unknown root version names 6, which protoBaseST reads since the rc6 parity programme (versions 2 to 8); rc6''s equivalent, version 9, is refused (rc6_framing.st)'.
      'permanent, rc6 reads versions 5 to 8'. #('rc4') }.
    { 'invalid'. 'segment-version-6'. #(#('accepted' nil)).
      'rc4''s vector of an unknown segment version names 6, which protoBaseST reads since the rc6 parity programme (versions 2 to 8); rc6''s equivalent, version 9, is refused (rc6_framing.st)'.
      'permanent, rc6 reads versions 5 to 8'. #('rc4') }.
    { 'invalid'. 'message-version'. #(#('accepted' nil)).
      'rc6''s vector of an unsupported protocol version is a message at version 16, which rc6 (protocol 17) refuses; protoBaseST speaks 16 between Tasks 19 and 20 (the precondition model before the format-8 records), so it reads the vector as its own'.
      'Task 20'. #('rc6') } }.

"The entries of one section, as an OrderedCollection."
ExpectedDifferences class >> forSection: aSection
  ^ (self all select: [:each | (each at: 1) = aSection and: [self _appliesTo: each]]) asOrderedCollection.

"An entry has an optional sixth item, the editions of the vectors it applies to; without it, both."
ExpectedDifferences class >> _appliesTo: anEntry
  ^ anEntry size < 6 or: [(anEntry at: 6) includes: Vectors edition].
