# M10. Meaning that changes

> **Status:** draft. Example 1 and the exercises run since phase 5, Task 13 (statements, attribution, notes
> and the acceptance policy). Examples 2 and 3 declare and accept migrations, so they skip until Task 15.

<!-- pending: phase 5, Task 15 (examples 2 and 3); example 1 and the exercises run -->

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

`PBAttribution fields:` names the four parts of an attribution; `PBAttribution agent:` is the short form
that names only who acted. A commit without one is stored with none: its author is unknown, not guessed.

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

The sum did not move; its meaning did, and the answer says so (M6's `since:`).

<!-- example: examples/model/10_meaning_that_changes_3_edge.st -->
```smalltalk
"An assistant acting for Ann may propose. The default policy does not let it accept."
proposal := db run: [:tr | tr semanticSession propose: 'alt_label' about: 'erp.Opportunity' value: { 'en' -> 'prospect' }]
    attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'ann' }).
lesson check: 'refused' signals: PBValidationError containing: 'the acceptance policy refuses this statement' during: [
    db run: [:tr | tr semanticSession accept: proposal] attributedTo: (PBAttribution fields: { 'agent' -> 'claude'. 'on_behalf_of' -> 'ann' })].
```

The default policy refuses an acceptance whose attribution is missing or names somebody acting on another's
behalf: an assistant suggests, a person agrees. `acceptPolicy:` sets another rule for a space, once. The
attribution is what the program declares; it is not proof of who the program is.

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

The tempting copy is the ticket that says "rename done". It was closed the day the script ran; a late
writer may have stored an old record since. The model's state `complete` is a claim that is checked when it
is made, and every reader converts through the migration, so the ticket can only be compared with the model.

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
nothing changes until somebody accepts.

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
```

<!-- example: examples/model/10_meaning_that_changes_exercises.st -->
```smalltalk
"Exercise 2: put a note on deal 1 under a name no module declares."
db run: [:tr | tr semanticSession note: (deals at: 1) named: 'region' value: 'EMEA'] attributedTo: (PBAttribution agent: 'ann').
lesson check: 'exercise 2, the note' is: ((db newTransaction model entityAt: (deals at: 1) cell) notes at: 'region') equals: 'EMEA'.
```

1. Nothing changed; both records remain, the second closing the first. 2. An entity note is read through `notes`;
it is not a fact of the kind, so no program that reads facts is affected.

## What this does not do

Each limit of the track is listed in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Migrations do not run yet.** Example 1 and the exercises run. Examples 2 and 3 declare and accept
  migrations, which Task 15 of phase 5 ports, and they skip until then.
- **The acceptance policy is set once, before the space's first transaction.** `proto_db` takes it when the
  space is opened; `acceptPolicy:` refuses a second policy, and a policy after a transaction has begun.
- **History is never rewritten.** A version before a backfill still holds the old records, converted when
  read.
- **A migration is not retracted.**
- **Previewing a migration without accepting it** (`proto_db`'s dry run) has no Smalltalk spelling planned.

*For maintainers:* phase 5 Tasks 13 (decision P5-39) and 15. The acceptance policy is decision P5-23.
