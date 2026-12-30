# M10. Meaning that changes

> **Status:** draft. Every example and the exercises run: example 1 since phase 5 (planned as 0.7.0), Task 13
> (statements, attribution, notes and the acceptance policy), examples 2 and 3 since Task 15 (migrations and
> the backfill).

[Model track](README.md) · [Glossary](glossary.md) · [Reading the Smalltalk](reading-smalltalk.md) · concept
page: [Meaning that changes](../../concepts/05-meaning-that-changes.md) · previous:
[M9, Rules and how strongly](09-rules-and-how-strongly.md) · next: chapter M11.

Programs: [examples/model/](../../../examples/model/README.md), the four files
`10_meaning_that_changes_*.st`.

M6 read a database whose words had changed. This chapter changes them.

## The problem

Sales decides that "opportunity" starts at the first qualified contact. Somebody edits a wiki page. The
amount is renamed to "contract value" by a script that rewrites every record, on a Friday, while people are
writing. A year later an auditor asks who changed what "amount" means, and why. The wiki has the latest
text, the script is gone, and the old reports that say `amount` now fail.

**The idea, in plain words.** Every change of meaning is written down in the database as a record of its
own, never by editing an old one. A change can wait for somebody to agree before it takes effect. A renamed
name is kept, and never given to something else. Old data is read in the new shape; rewriting it is done
later, at leisure.

**Its name.** The record of one change is a [statement](glossary.md) (M6). One that waits for agreement is a
[**proposal**](glossary.md); agreeing to it is its [**acceptance**](glossary.md). Who wrote it, on whose
behalf, doing what, from what source, is its [**attribution**](glossary.md), written once per commit. A
declared change of shape is a [migration](glossary.md) (M6). A name that is never removed or reused is a
[**perennial name**](glossary.md). Rewriting the stored records into the new shape is a
[**backfill**](glossary.md).

**For a Smalltalker.** A Monticello version has an author, a date and a message, and a branch waits to be
merged. Here each change of meaning carries its author and reason itself, and it is a fact the program can
read, not a property of a file.

## Examples

<!-- example: examples/model/10_meaning_that_changes_1_simple.st -->
```smalltalk
"The ERP and three deals, loaded by an import that says where they came from."
db run: [:tr | tr installModule: 'erp_model'].
deals := db run: [:tr | | s ann pat |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe'. 'company' -> 'Globex' }.
    #(1 2 3) collect: [:n |
        s create: 'erp.Opportunity' with: { 'number' -> n. 'title' -> ('Deal ' , n printString). 'amount' -> (Decimal fromString: (#('1000' '2000' '3000') at: n)). 'owner' -> ann. 'contact' -> pat }]]
    attributedTo: (PBAttribution fields: { 'agent' -> 'loader'. 'activity' -> 'crm-import' }).
```

The programs start as M7 shows. An attribution has four parts: `agent` (who acted), `on_behalf_of` (for whom, when
acting for another), `activity` (what was being done) and `source` (where the data came from). `agent` is required.
`PBAttribution fields:` takes any of the four; `PBAttribution agent:` is the short form that names only who acted. A commit without one is stored with none: its author is unknown, not guessed.

### 1. Simple: propose, then accept

<!-- example: examples/model/10_meaning_that_changes_1_simple.st -->
```smalltalk
"Ann proposes a definition. It is recorded, and nothing anyone reads changes."
meaning := 'A possible sale: from the first qualified contact until it is won or lost'.
proposal := db run: [:tr | tr semanticSession propose: 'definition' about: 'erp.Opportunity' value: { 'en' -> meaning }]
    attributedTo: (PBAttribution agent: 'ann').
view := db newTransaction model.
lesson check: 'the old meaning still holds' is: (view describe: 'erp.Opportunity') meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
```

<!-- example: examples/model/10_meaning_that_changes_1_simple.st -->
```smalltalk
"Carla accepts it, with a reason. The acceptance is a second record; the proposal is not edited."
db run: [:tr | tr semanticSession accept: proposal reason: 'agreed with sales'] attributedTo: (PBAttribution agent: 'carla').
view := db newTransaction model.
lesson check: 'the new meaning is in force' is: (view describe: 'erp.Opportunity') meaning equals: meaning.
states := (view statementsAbout: 'erp.Opportunity') collect: [:each | each at: 'status'].
lesson check: 'two records' is: states asArray equals: #('proposed' 'accepted').
lesson check: 'the acceptance says who' is: (((view statementsAbout: 'erp.Opportunity') last at: 'attribution') at: 'agent') equals: 'carla'.
```

`propose:about:value:` answers the new record's id. A proposal changes no meaning, so it never conflicts
with the people writing data.

A record's `status` says what sort of record it is, and never changes, because no record is edited: the proposal
keeps saying `proposed` after it is accepted. An acceptance, a withdrawal or a retraction is a further record that
names, in `supersedes`, the one it closes. So a proposal is still open when its status is `proposed` and no record
supersedes it (exercise 1 asks exactly that). Acceptance checks the data: a change that would make a rule refuse
what is stored is refused. A proposal reserves nothing, so two proposals about one subject may both wait. Accepting
two definitions of one subject with different texts is a conflict: neither applies, the module's definition
answers, and the description lists the pair under `'conflicts'`. Use `replace:with:reason:` to change a meaning that
was accepted. A program sees an accepted change in its next transaction: each one reads one version.

### The kinds of statement

`propose:about:value:` takes the kind of the statement, the element it is about (`'Type'` or `'Type.name'`, unless
said otherwise) and a value whose shape the kind fixes. A "language map" is `{ 'en' -> 'text' }`, one non-empty text
per language tag.

| Kind | What it says | `value:` |
| --- | --- | --- |
| `'definition'` | What a term means | language map |
| `'pref_label'` | The name to show | language map |
| `'alt_label'` | Another word for it (it joins the synonyms) | language map |
| `'hidden_label'` | A spelling to recognise but not to show | language map |
| `'scope_note'`, `'example'`, `'history_note'`, `'editorial_note'` | A note of that sort about the term | language map |
| `'value_meaning'` | What one value of a fact means; the subject is `'Type.attr=value'` | language map |
| `'not_to_confuse_with'` | A term easily taken for this one | the path of the other element, a string |
| `'mapping'` | The matching term of an outside vocabulary | `{ relation. term }`, the relation `'exact'`, `'close'`, `'broader'` or `'narrower'` |
| `'origin'` | How the values come about | `'entered'`, `'derived'`, `'imported'` or `'inferred'` |
| `'defined_concept'` | A [**defined concept**](glossary.md): a new computed fact stated as data; the subject is `'Type.name'` with a name nobody has used | an expression tree; `#('const' 0)` is the constant 0 |
| `'verified_query'` | A question known to be asked correctly; the subject is a type or `'module:name'` | `{ 'question' -> text. 'tree' -> query tree. 'parameters' -> ... }` |
| `'rule_level'` | A new level for an operational rule, `'Type.constraint'` (M9) | `'warned'`, `'audited'` or `'described'` |
| `'rule_exception'` | One entity let off an operational rule (M9) | `{ cell name. reason }` |
| `'migration'` | A change of shape (M6) | written with `proposeMigration:about:to:conversion:reason:` |
| `'data_extension'` | New elements for a kind, stored as data | written with `proposeExtensionOf:elements:entity:` |
| `'data_type'` | A new kind stored as data (M12) | written with `proposeType:supertypes:elements:entity:` |

A rule is made structural with `promote:reason:` (M9), not with `'rule_level'`. The exact checks of each kind are in
[`statements.st`](../../../src/protobase/statements.st).

### 2. Realistic: a rename that rewrites nothing

<!-- example: examples/model/10_meaning_that_changes_2_realistic.st -->
```smalltalk
"Rename amount to contract_value: declare it, then accept it. No stored record is rewritten."
migration := db run: [:tr | | s id |
    s := tr semanticSession.
    id := s proposeMigration: 'rename' about: 'erp.Opportunity.amount' to: { 'name' -> 'contract_value' } conversion: nil reason: 'finance calls it the contract value'.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
view := db newTransaction model.
lesson check: 'the new name reads' is: (view entityAt: (deals at: 1) cell) contract_value printString equals: '1000'.
lesson check: 'the old name still reads' is: (view entityAt: (deals at: 1) cell) amount printString equals: '1000'.
lesson check: 'the migration is declared' is: (((view describe: 'erp.Opportunity') migrations first) at: 'state') equals: 'declared'.
```

The `conversion:` is how a stored value is turned into the new shape; a rename keeps the value, so it is `nil`.

No record was touched: a stored deal still says `amount`, and is converted each time it is read. The old
name keeps working wherever it was used, including in the model's own computed facts (M4).

<!-- example: examples/model/10_meaning_that_changes_2_realistic.st -->
```smalltalk
"A backfill rewrites the stored records in batches, as ordinary commits, when somebody chooses."
done := db backfill: migration attributedTo: (PBAttribution agent: 'carla') batch: 2.
lesson check: 'three rewritten' is: (done at: 'converted') equals: 3.
lesson check: 'nothing left' is: (done at: 'remaining') equals: 0.
lesson check: 'the migration is complete' is: (done at: 'state') equals: 'complete'.
```

A backfill can be stopped and started: it asks the database what is left, and the migration becomes
`complete` only when a commit finds no record in the old shape.

### 3. At an edge: notes on answers, who may accept, and names for good

This example is about notes that travel with answers (caveats). A different thing with a similar name is an
[**entity note**](glossary.md): a named value that whoever needs it attaches to one entity, outside the model, with
`note: aHandle named: aName value: aValue` on the semantic session. It changes no fact and no rule reads it, and a
name the model declares cannot be used; exercise 2 writes one and reads it back.

<!-- example: examples/model/10_meaning_that_changes_3_edge.st -->
```smalltalk
"A definition accepted after a series of figures began travels with the next answer as a caveat."
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'definition' about: 'erp.Opportunity.amount' value: { 'en' -> 'The list price of the sale' }.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
total := (((db newTransaction model extentOf: 'erp.Opportunity') aggregate: (PBAggregate sum: 'amount')) since: 2) answer.
lesson check: 'the figure says its meaning changed' is: (total caveats detect: [:each | (each at: 'kind') = 'definition_changed']) notNil equals: true.
```

The sum did not move; its meaning did, and the answer says so. `since:` (M6) takes the number of the version a
series of figures started at, as `db history` numbers them: here 2, the version right after the three deals were
loaded, and before the new definition.

<!-- example: examples/model/10_meaning_that_changes_3_edge.st -->
```smalltalk
"An assistant acting for Ann may propose. The default policy does not let it accept."
proposal := db run: [:tr | tr semanticSession propose: 'alt_label' about: 'erp.Opportunity' value: { 'en' -> 'prospect' }]
    attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'ann' }).
lesson check: 'refused' signals: PBValidationError containing: 'the acceptance policy refuses this statement' during: [
    db run: [:tr | tr semanticSession accept: proposal] attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'ann' })].
```

The default policy refuses an acceptance whose attribution is missing or names somebody acting on another's
behalf: an assistant suggests, a person agrees. `acceptPolicy:` sets another rule for a space, once and before its
first transaction, as a block of the statement and the attribution that answers whether to allow it. To let only
Carla accept, send it before `newDatabase:`:
`space acceptPolicy: [:statement :attribution | attribution notNil and: [(attribution at: 'agent') = 'carla']]`.
The attribution is what the program declares; it is not proof of who the program is.

The next program renames `amount` and then tries to give the old name to something new: a defined concept named
`amount` that would always be 0.

<!-- example: examples/model/10_meaning_that_changes_3_edge.st -->
```smalltalk
"Rename amount. The old name is kept and can never name anything else."
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s proposeMigration: 'rename' about: 'erp.Opportunity.amount' to: { 'name' -> 'contract_value' } conversion: nil reason: nil.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
lesson check: 'the old name is taken for good' signals: PBValidationError containing: 'is perennial on' during: [
    db run: [:tr | tr semanticSession propose: 'defined_concept' about: 'erp.Opportunity.amount' value: #('const' 0)] attributedTo: (PBAttribution agent: 'carla')].
```

Had `amount` been free for reuse, every old record and report saying `amount` would have two meanings.

<!-- example: examples/model/10_meaning_that_changes_3_edge.st -->
```smalltalk
"Undoing a change is a new record with a reason, never an edit."
accepted := db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'definition' about: 'erp.Person' value: { 'en' -> 'A customer company''s contact' }.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
db run: [:tr | tr semanticSession retract: accepted reason: 'it excludes suppliers'' contacts'] attributedTo: (PBAttribution agent: 'carla').
view := db newTransaction model.
lesson check: 'the first meaning is back' is: (view describe: 'erp.Person') meaning equals: 'A contact at a customer company'.
lesson check: 'and every record is kept' is: ((view statementsAbout: 'erp.Person') collect: [:each | each at: 'status']) asArray equals: #('proposed' 'accepted' 'retracted').
```

The retraction is a third record: it names the acceptance it ends and its reason, and the definition that held
before is in force again.

## Ask the model

The question: **"What does this word mean now, what did it mean before, who changed it and why?"** The
database answers with the description of the kind, the statements about it (`statementsAbout:`), each with
its status, attribution and reason, and the migrations of a description with their state.

## The copy that drifts

The tempting copy is the ticket that says "rename done". It was closed the day the script ran, and if a late
writer stores an old record afterwards, whoever trusts the ticket reads only `contract_value` and misses it. The
model's state `complete` is also a claim about one moment: it is checked when it is made. The difference is that
nothing depends on it staying true. The migration stays in the model, and every reader converts any record still
in the old shape, whenever it was stored.

## Where Python sees the same thing

A proposal, from chapter 9 of `proto_db`'s semantic tutorial
(`docs/tutorial/semantic-model/09-statements-and-attribution.md` at the tag `v2.0.0rc6`):

<!-- python: docs/tutorial/semantic-model/09-statements-and-attribution.md -->
```python
def propose(tr):
    return semantic(tr).propose("definition", "erp.Opportunity", {"en": MEANING},
                                evidence=("crm:glossary/opportunity",))
```

A rename, from chapter 11 (`docs/tutorial/semantic-model/11-migrations.md` at the tag):

<!-- python: docs/tutorial/semantic-model/11-migrations.md -->
```python
def rename_amount(tr):
    return semantic(tr).declare_migration("rename", "erp.Opportunity.amount", to={"name": "contract_value"})
```

`declare_migration` is `proposeMigration:about:to:conversion:reason:` in Smalltalk: the name says that
nothing changes until somebody accepts. This chapter runs a rename only; the other operations (a new type, retiring
an element, relaxing or tightening a rule, and others), and a `conversion:` expression that turns old values into
new ones, are listed in the [reference](../../reference.md).

## Exercises

The solutions are in
[`examples/model/10_meaning_that_changes_exercises.st`](../../../examples/model/10_meaning_that_changes_exercises.st).

1. Propose a definition and withdraw it. What does a reader of the model see?
2. Put an entity note on deal 1 under a name no module declares.

**Solutions.**

<!-- example: examples/model/10_meaning_that_changes_exercises.st -->
```smalltalk
"Exercise 1: propose a definition and withdraw it. What does a reader see?"
proposal := db run: [:tr | tr semanticSession propose: 'definition' about: 'erp.Opportunity' value: { 'en' -> 'Any deal, signed or not' }]
    attributedTo: (PBAttribution agent: 'ann').
db run: [:tr | tr semanticSession withdraw: proposal reason: 'too vague'] attributedTo: (PBAttribution agent: 'ann').
view := db newTransaction model.
lesson check: 'exercise 1, the meaning is unchanged' is: (view describe: 'erp.Opportunity') meaning equals: 'A possible sale to a customer, owned by a user, moving through stages'.
lesson check: 'exercise 1, both records remain' is: ((view statementsAbout: 'erp.Opportunity') collect: [:each | each at: 'status']) asArray equals: #('proposed' 'superseded').
records := view statementsAbout: 'erp.Opportunity'.
open := records select: [:r | (r at: 'status') = 'proposed' and: [(records anySatisfy: [:o | (o at: 'supersedes') = (r at: 'id')]) not]].
lesson check: 'exercise 1, no proposal is still open' is: open size equals: 0.
```

<!-- example: examples/model/10_meaning_that_changes_exercises.st -->
```smalltalk
"Exercise 2: put an entity note on deal 1 under a name no module declares."
db run: [:tr | tr semanticSession note: (deals at: 1) named: 'region' value: 'EMEA'] attributedTo: (PBAttribution agent: 'ann').
lesson check: 'exercise 2, the note' is: ((db newTransaction model entityAt: (deals at: 1) cell) notes at: 'region') equals: 'EMEA'.
```

1. Nothing changed; both records remain, the second closing the first. The second record's status is
`superseded`: that is the status of the record a withdrawal writes. The proposal keeps its status, `proposed`; it is
closed because the later record names it in `supersedes` (a [**superseded**](glossary.md) proposal is one closed so,
before anyone accepted it). (A retraction, which ends an accepted statement, writes `retracted`. `supersede:at:with:` of M12 is
another thing: it ends the period of a fact in the business.) 2. An entity note is read through `notes`;
it is not a fact of the kind, so no program that reads facts is affected.

## What this does not do

Each limit of the track is listed in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **The acceptance policy is set once, before the space's first transaction.** `proto_db` takes it when the
  space is opened; `acceptPolicy:` refuses a second policy, and a policy after a transaction has begun.
- **History is never rewritten.** A version before a backfill still holds the old records, converted when
  read.
- **A migration is not retracted.**
- **Previewing a migration is a separate call.** `proto_db`'s dry run is `aDatabase dryRun: aMigration` (or
  `dryRun: aMigration asOf: anEntry sample: n`): it converts a sample in memory, writes nothing and is not shown here.

*For maintainers:* phase 5 Tasks 13 (decision P5-39) and 15 (decision P5-42). The acceptance policy is decision
P5-23.
