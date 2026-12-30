# M9. Rules and how strongly

> **Status:** draft. protoBaseST writes the model, checks its enforced rules (phase 5, planned as 0.7.0, Tasks 9 to
> 11) and checks, reports and audits its warned and audited rules (Task 12), and promotes a rule to structural
> (Task 15): every example and the exercises run and their figures are checked. The figures repeat those of
> `proto_db`'s tutorial on the same data.

[Model track](README.md) · [Glossary](glossary.md) · [Reading the Smalltalk](reading-smalltalk.md) · concept
page: [Rules and how strongly they hold](../../concepts/04-rules-and-how-strongly.md) · previous:
[M8, Modules and extension](08-modules-and-extension.md) · next:
[M10, Meaning that changes](10-meaning-that-changes.md).

Programs: [examples/model/](../../../examples/model/README.md), the four files
`09_rules_and_how_strongly_*.st`.

## The problem

"A probability is between 0 and 1" is written in the form where people type the probability. A nightly
import writes probabilities too, and so does a support script, and neither goes through the form. The rule
was never the database's; it was the form's copy of it.

"A deal above 50000 needs a second approval" is another sort of sentence. A database that refused every such
deal would refuse the business's own good news, and someone would switch the rule off.

**The idea, in plain words.** State every rule once, in the model, so that every way of writing meets it, and
say for each how strongly it holds: refused, reported, reviewed later, or only stated.

**Its name.** A rule about the entities of one kind is a [**constraint**](glossary.md); one that every stored
entity satisfies at every moment is an [**invariant**](glossary.md). How strongly a rule is held is its
[**rule level**](glossary.md): `structural` (the write is refused), `warned` (the write commits and the
commit records the violation), `audited` (as warned, and also meant to be reviewed over everything stored)
or `described` (stated, never checked on a write). The level decides only what a write checks: a review can be
asked of any rule that is not structural. So a write treats `warned` and `audited` alike; `audited` adds the stated
intention that someone reviews the stored data. Warned, audited and described rules are together the
[**operational rules**](glossary.md): none of them refuses. What a commit records about the rules it broke is its
[**commit report**](glossary.md). A review of everything stored against a rule is an [**audit**](glossary.md).

**For a Smalltalker.** A constraint is what you write as an assertion in a setter, or check in a test. The
difference is that it is declared once and applies to every writer, and that its strength is part of it: a
test cannot say "report this, but let it through".

## Examples

The programs install `erp_model` and the module `erp_rules`, which adds two rules to `erp.Opportunity`:
`amount_cap` (`amount <= 50000`, warned) and `positive_amount` (`amount > 0`, audited). The model itself
already declares `probability_range`, structural. Four deals are stored, with amounts 12000, 0, 0 and 30000.
The programs start as M7 shows (the `Import from:` lines, the space and `newDatabase:`).

A rule is declared with `PBInvariant expression:with:`, among the descriptors of a kind. The structural rule of
`erp_model` gives no level and no `enforced`, so it is enforced; `message` is the text of the refusal:

<!-- module: src/protobase/modules/erp_model.st -->
```smalltalk
      PBInvariant expression: 'probability >= 0 and probability <= 1'
        with: { 'name' -> 'probability_range'. 'meaning' -> 'A probability is between 0 and 1'.
                'message' -> 'The probability {probability} is not between 0 and 1' } }.
```

A warned rule and an audited rule say `'enforced' -> false` and name their `level`. This is the whole of
`erp_rules` after its `Import from:` line, which adds both to a kind another module declares (M8):

<!-- module: src/protobase/modules/erp_rules.st -->
```smalltalk
PBModule subclass: #ErpRulesModule.
ErpRulesModule class >> moduleName  ^ 'erp_rules'.
ErpRulesModule class >> depends     ^ #('erp_model').
ErpRulesModule class >> extensions  ^ { ErpRulesOpportunity }.

"erp_rules.py:14-21 (class OpportunityRules(Extension)): the two invariants of __constraints__, in their order."
PBExtension subclass: #ErpRulesOpportunity.
ErpRulesOpportunity class >> extends ^ 'erp.Opportunity'.
ErpRulesOpportunity class >> descriptors
  ^ { PBInvariant expression: 'amount <= 50000'
        with: { 'name' -> 'amount_cap'. 'enforced' -> false. 'level' -> 'warned'.
                'meaning' -> 'A deal above 50000 needs a second approval' }.
      PBInvariant expression: 'amount > 0'
        with: { 'name' -> 'positive_amount'. 'enforced' -> false. 'level' -> 'audited'.
                'meaning' -> 'An opportunity has a positive amount' } }.
```

<!-- example: examples/model/09_rules_and_how_strongly_1_simple.st -->
```smalltalk
"The ERP, its two rules that report instead of refusing, and four deals, two of them for 0."
db run: [:tr | tr installModule: 'erp_model'].
db run: [:tr | tr installModule: 'erp_rules'].
deals := db run: [:tr | | s ann pat |
    s := tr semanticSession.
    ann := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann Lee' }.
    pat := s create: 'erp.Person' with: { 'name' -> 'Pat Doe'. 'company' -> 'Globex' }.
    #(1 2 3 4) collect: [:n |
        s create: 'erp.Opportunity' with: { 'number' -> n. 'title' -> ('deal ' , n printString). 'amount' -> (Decimal fromString: (#('12000' '0' '0' '30000') at: n)). 'owner' -> ann. 'contact' -> pat }]].
```

### 1. Simple: refused, or reported

<!-- example: examples/model/09_rules_and_how_strongly_1_simple.st -->
```smalltalk
"A structural rule of the model: a probability is between 0 and 1. The write is refused."
lesson check: 'refused' signals: PBValidationError containing: 'The probability 2 is not between 0 and 1' during: [
    db run: [:tr | tr semanticSession update: (deals at: 1) with: { 'probability' -> (Decimal fromString: '2') }]].
```

<!-- example: examples/model/09_rules_and_how_strongly_1_simple.st -->
```smalltalk
"A warned rule: a deal above 50000 needs a second approval. The write commits, and the commit says so."
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
lesson check: 'the amount is stored' is: (db newTransaction model entityAt: (deals at: 4) cell) amount printString equals: '60000'.
report := db newTransaction semanticSession commitReport first.
lesson check: 'the commit report names the rule' is: (report at: 'rule') equals: 'erp.Opportunity.amount_cap'.
lesson check: 'with one violator' is: (report at: 'violators') size equals: 1.
```

The same database, the same program, two outcomes: the structural rule refuses, the warned one records and
lets through. The report belongs to the commit that wrote; the next commit replaces it. `commitReport`, asked of a
new transaction, which has committed nothing itself, answers the report of the commit that wrote the version this
transaction reads: here, the update just made.

### 2. Realistic: an audit, and the answers it marks

<!-- example: examples/model/09_rules_and_how_strongly_2_realistic.st -->
```smalltalk
"A warned rule looks only at what a commit touches. An audit reads every stored deal."
report := db run: [:tr | tr semanticSession audit: 'erp.Opportunity.positive_amount'].
lesson check: 'four checked' is: (report at: 'checked') equals: 4.
lesson check: 'two conform' is: (report at: 'conforming') equals: 2.
lesson check: 'two violate' is: (report at: 'violators') size equals: 2.
```

`audit:` checks the rule over every stored deal and records what it found about one version of the database.
The two deals of 0 violate `positive_amount`. The commit that loaded them already reported them, since a
warned or audited rule is checked on every write, but that report belonged to that commit alone. The audit finds
them again, in everything stored.

<!-- example: examples/model/09_rules_and_how_strongly_2_realistic.st -->
```smalltalk
"The report is about one version and stays true of it. The description of the kind shows the latest one."
lesson check: 'the description names the report''s version' is: ((((db newTransaction model describe: 'erp.Opportunity') at: 'reports') at: 'positive_amount') at: 'version') equals: (report at: 'version').
```

A report never becomes wrong: it says what was true of a named version. The database moves on to later versions, so the report may no longer describe the newest one; `'version'` says which one it describes.

<!-- example: examples/model/09_rules_and_how_strongly_2_realistic.st -->
```smalltalk
"A sum over the amounts is a correct sum of what is stored, and says which rules some of it breaks."
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
answer := ((db newTransaction model extentOf: 'erp.Opportunity') aggregate: (PBAggregate sum: 'amount')) answer.
lesson check: 'the sum' is: (answer rows first at: 'sum') printString equals: '72000'.
lesson check: 'with a caveat for each rule' is: ((answer caveats collect: [:each | each at: 'rule']) asSortedCollection: [:a :b | a < b]) asArray equals: #('erp.Opportunity.amount_cap' 'erp.Opportunity.positive_amount').
```

An answer that reads a fact a rule governs carries a [caveat](glossary.md) (M5): the number is returned, with
the sentence that says which rules some of the data breaks. The reader judges; the database does not guess.

### 3. At an edge: an exception, and making a rule strict

A [**rule exception**](glossary.md) says that one entity is let off one rule, and why. (It has nothing to do with
a Smalltalk exception, which `on:do:` catches.) It is for an operational rule, never for a structural one: "every
stored deal satisfies this" could not be true with exceptions. It is written as a statement, proposed and then
accepted; this chapter only uses the two messages, and [M10](10-meaning-that-changes.md) explains them and lists
[every kind of statement](10-meaning-that-changes.md#the-kinds-of-statement) with the shape of its `value:`. Here
one program does both, with `carla` as the author: a shortcut of the example, allowed by the default policy because
a named person signs the commit. The value of a `rule_exception` is the entity's cell and the reason.

<!-- example: examples/model/09_rules_and_how_strongly_3_edge.st -->
```smalltalk
"An exception names one deal and says why. It is recorded, with its author, and then accepted."
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'rule_exception' about: 'erp.Opportunity.amount_cap' value: { (deals at: 4) cell. 'approved by the board' }.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
lesson check: 'the exempted deal is not reported' is: db newTransaction semanticSession commitReport size equals: 0.
```

The record of the exception is a statement (M6), with its author.

<!-- example: examples/model/09_rules_and_how_strongly_3_edge.st -->
```smalltalk
"Promoting a rule makes it refuse. It is allowed only if every stored deal already satisfies it."
lesson check: 'two deals still break it' signals: PBValidationError containing: 'positive_amount' during: [
    db run: [:tr | tr semanticSession promote: 'erp.Opportunity.positive_amount' reason: 'every deal carries its value'] attributedTo: (PBAttribution agent: 'carla')].
```

<!-- example: examples/model/09_rules_and_how_strongly_3_edge.st -->
```smalltalk
"Fix the two deals the audit would name, then promote; from then on an amount of 0 is refused."
db run: [:tr | | s |
    s := tr semanticSession.
    s update: (deals at: 2) with: { 'amount' -> (Decimal fromString: '500') }.
    s update: (deals at: 3) with: { 'amount' -> (Decimal fromString: '800') }].
db run: [:tr | tr semanticSession promote: 'erp.Opportunity.positive_amount' reason: 'every deal carries its value'] attributedTo: (PBAttribution agent: 'carla').
lesson check: 'now it refuses' signals: PBValidationError containing: 'positive' during: [
    db run: [:tr | tr semanticSession update: (deals at: 1) with: { 'amount' -> (Decimal fromString: '0') }]].
```

Raising a rule to structural checks everything stored in the same transaction, so a violating write cannot
slip in between the check and the commit.

## Ask the model

The question: **"Which rules apply to an opportunity, how strongly does each hold, and what is broken now?"**
The description of `erp.Opportunity` lists its constraints and, for each rule that has been audited, the latest report with
the version it was about (example 2).

## The copy that drifts

The tempting copy is the form's validator, or a check in an API handler. It holds on its own path and no
other: the correction script that writes around the form writes a probability of 1.5 and nobody is told. The
model's constraint is on every path, because the write itself is checked.

## Where Python sees the same thing

`proto_db`'s rules module (`examples/tutorial/erp_rules.py` at the tag `v2.0.0rc6`):

<!-- python: examples/tutorial/erp_rules.py -->
```python
class OpportunityRules(Extension):
    __extends__ = "erp.Opportunity"
    __constraints__ = (
        Invariant("amount <= 50000", name="amount_cap", enforced=False, level="warned",
                  meaning="A deal above 50000 needs a second approval"),
        Invariant("amount > 0", name="positive_amount", enforced=False, level="audited",
                  meaning="An opportunity has a positive amount"),
    )
```

and an audit, from chapter 10 of its semantic tutorial
(`docs/tutorial/semantic-model/10-rules-and-reports.md` at the tag):

<!-- python: docs/tutorial/semantic-model/10-rules-and-reports.md -->
```python
def audit(tr):
    return semantic(tr).audit("erp.Opportunity.positive_amount")
```

`enforced=True`, the default, is `proto_db`'s structural level: the rule refuses. `enforced=False` with a
`level` is one of the other three.

## Exercises

The solutions are in
[`examples/model/09_rules_and_how_strongly_exercises.st`](../../../examples/model/09_rules_and_how_strongly_exercises.st).

1. Which rules does an opportunity have?
2. Raise deal 4 to 60000 and audit the cap, `amount_cap`, which is only warned. Then make it `described`. What
   changes in what the model says, and can it still be audited?

**Solutions.**

<!-- example: examples/model/09_rules_and_how_strongly_exercises.st -->
```smalltalk
"Exercise 1: which rules does an opportunity have?"
names := (db newTransaction model describe: 'erp.Opportunity') constraints collect: [:each | each at: 'name'].
lesson check: 'exercise 1, the structural rule of the model' isTrue: (names includes: 'probability_range').
lesson check: 'exercise 1, the warned rule' isTrue: (names includes: 'amount_cap').
lesson check: 'exercise 1, the audited rule' isTrue: (names includes: 'positive_amount').
```

<!-- example: examples/model/09_rules_and_how_strongly_exercises.st -->
```smalltalk
"Exercise 2: raise deal 4 to 60000 and audit the cap, a warned rule. Then make it described."
db run: [:tr | tr semanticSession update: (deals at: 4) with: { 'amount' -> (Decimal fromString: '60000') }].
report := db run: [:tr | tr semanticSession audit: 'erp.Opportunity.amount_cap'].
lesson check: 'exercise 2, four checked' is: (report at: 'checked') equals: 4.
lesson check: 'exercise 2, one violator' is: (report at: 'violators') size equals: 1.
db run: [:tr | | s id |
    s := tr semanticSession.
    id := s propose: 'rule_level' about: 'erp.Opportunity.amount_cap' value: 'described'.
    s accept: id] attributedTo: (PBAttribution agent: 'carla').
lesson check: 'exercise 2, the model states the new level' isTrue: ((db newTransaction semanticSession verbalization: 'erp.Opportunity') includes: 'Rule amount_cap (described): A deal above 50000 needs a second approval.').
report := db run: [:tr | tr semanticSession audit: 'erp.Opportunity.amount_cap'].
lesson check: 'exercise 2, a described rule is still audited' is: (report at: 'violators') size equals: 1.
```

1. The model's `probability_range` and the two of `erp_rules` (and one rule for each required fact).
2. The audit needs no change of level: it checks four deals and finds deal 4. The level changes by a statement,
accepted, and the sentence the model states about the rule then says `described`: a write no longer checks it. An
audit still does.

## What this does not do

Each limit of the track is listed in [`not-done.md`](../../not-done.md#limits-of-the-model-track).

- **Rules in Python code are not run.** A rule whose condition is a Python function is evaluated by
  `proto_db` only.
- **A report is not a live score.** It says what was true of one version.
- **A `described` rule is never checked on a write.** Only an audit looks at it.

*For maintainers:* phase 5 Tasks 11 (enforced invariants, done: decisions P5-37, P5-38), 12 (rule levels,
exceptions, audits and reports, done: decision P5-40) and 15 (promotion). `commitReport` is in the S5-W table of the
reference; it is the session's view of the report of the commit that wrote its version (rc6 `commit_report()`).
