"EXPECT: ok 4"
"The check of the root __semanticNotes (rc6 catalog/atoms.py notes_value :929; phase 5 fix wave, ledger line 187):
 PBEntityReader class >> notesValue: answers nil and a PBDictionary as they are and refuses any other value with
 PBCorruptionError and rc6's text (taken from rc6: notes_value('x') and notes_value(7)). Every reader of the root goes
 through it: the session's reads (PBEntityReader >> _notesTable) and the commit's merge of the pending notes
 (PBTransaction, before PBSemanticCommit notesRoot:with:), which before took the stored value unchecked."
Import from: 'protobase'.
Import from: '_check'.

| c refusal |
c := Check new.
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
c that: 'an absent root reads as no notes'
  is: (PBEntityReader notesValue: nil) isNil equals: true.
c that: 'a Dictionary is the table'
  is: (refusal value: [PBEntityReader notesValue: PBDictionary new]) equals: 'no error'.
c that: 'a str is corruption, with rc6''s text'
  is: (refusal value: [PBEntityReader notesValue: 'x'])
  equals: #(#PBCorruptionError 'Semantic root ''__semanticNotes'': its value is a str, not a Dictionary').
c that: 'an int is corruption, with rc6''s text'
  is: (refusal value: [PBEntityReader notesValue: 7])
  equals: #(#PBCorruptionError 'Semantic root ''__semanticNotes'': its value is a int, not a Dictionary').
c report displayNl.
