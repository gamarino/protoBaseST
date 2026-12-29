# Meaning that changes

[Concept guide](README.md) · previous: [Rules and how strongly they hold](04-rules-and-how-strongly.md) ·
next: [One truth, many consumers](06-one-truth-many-consumers.md)

> **Status:** this page has no code. Reading earlier versions (chapter M6, drafted) runs, against a database Python
> wrote (protoBaseST reads the model from 0.5.0); recording changes of meaning (chapter M10, drafted) runs too
> (writing the model is not yet released; planned as 0.7.0).

## A situation in the ERP

In March the board saw a pipeline of 17000 for Ann. Today the same deals give 20000, because last
quarter the sales director decided that won deals stay in the pipeline. An auditor asks three questions:

- What did "pipeline" mean in March, when the board saw 17000?
- Who changed it, when, and why?
- Which reports read the pipeline since then, and do they know the meaning changed under them?

In most systems the honest answers are "we think it was the open deals", "probably the developer, ask
around", and "no idea". The old definition was overwritten, and the reason lives in an email.

Meanwhile an assistant is asked "what is Ann's revenue?". The business has never defined revenue. The
assistant could make up a definition and answer; a report would then repeat its number.

## The idea in plain words

**Every change of meaning is itself recorded**, as a short entry: what changed, the new meaning, who
stated it, when, on whose behalf, and why. The entry is never edited afterwards.

**The old meaning stays readable.** The database keeps every version of the model, as it keeps every
version of the data, so "what did pipeline mean in March?" has an exact answer, read from March.

**A suggestion is not a change.** Anyone, a person or an assistant, may suggest a new meaning ("define
revenue as the amount of the won deals"). The suggestion is recorded and changes nothing anyone reads
until someone with the authority to do so accepts it.

**Names are never removed and never reused.** A retired attribute keeps its name forever, so an old
report that names it is not silently answered by something new that took its place. A rename or a change
of type is declared, and old data is read in the new shape.

**An answer says when the ground moved.** A question that reads something whose definition changed since
a given moment gets its answer together with a note saying so.

## Their names

- A moment of the database is a **version**; reading the database as it was at a version is an
  **as-of read**.
- The recorded entry for a change of meaning is a **statement**; who stated it, when and why is its
  **attribution**.
- A suggestion waiting for acceptance is a **proposal**; making it part of the model is **accepting** it.
- A declared change of shape (a rename, a new type, retiring an attribute) is a **migration**.
- A name that is never removed or reused is a **perennial name**.
- The note that travels with an answer is a **caveat**.

```text
  March                          June                              today
  ───●──────────────────────────────●─────────────────────────────────●────────>
     pipeline = open deals          statement: pipeline = not lost      pipeline = not lost
     (board saw 17000)              by: the sales director              report reads it,
                                    why: forecast must not drop         with a caveat:
                                         on the day a deal closes       "changed since March"

  as of March ──> "open deals"      proposal: revenue = won deals
                                    by: assistant, on behalf of Ann
                                    status: proposed (changes nothing yet)
```

## Honest limits

**Attribution is declared, not proven.** The database records the name the writer gives; it does not
check it. A program that says it is the director is recorded as the director. Who may accept a proposal
is decided by a rule that is not stored in the database: each program supplies it when it opens the
database, before reading or writing anything, and the database applies it to the name declared without
checking the name. By default an acceptance is refused when its attribution names no one, or says that it is
made on behalf of someone, as an assistant's always does (it acts for a person); so an assistant can propose
but not accept. A program may supply another rule; as an illustration only, one that lets just the sales
director's tool accept definitions of sales terms. Because each program brings its own rule, the rule guards
a program against its own mistakes, such as letting its assistant accept; it does not stop a program that
brings a laxer rule, or someone who lies about a name.

## For a Smalltalker

An image keeps a change log of source, and Monticello or Tonel (Smalltalk's tools for versioning code)
keep versions of code. Here the thing versioned is the meaning of the business, and it is versioned in the
database every program reads, so a Python report from June and a Smalltalk program reading through
protoBaseST (chapter M6 does) can both ask what a term meant in March and get the same answer.

## Where it runs

The model tutorial reads versions and as-of definitions, a migration as a reader sees it, and the caveat of a
series across a change of meaning in chapter [M6 (History)](../tutorial/model/06-history.md), a draft; it makes
statements, proposals, migrations and perennial names run in chapter
[M10 (Meaning that changes)](../tutorial/model/10-meaning-that-changes.md). See
[From idea to chapter](README.md#from-idea-to-chapter).
