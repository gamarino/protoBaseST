# Reading the Smalltalk of the model track

> **Status:** this page reads code; it runs none. Which chapters' programs run today is in each
> chapter's status note.

[Model track](README.md) · [Glossary](glossary.md)

The programs of the model track are written in protoST, a Smalltalk. This page is for a reader who knows
Python and has never read Smalltalk. It covers what the chapters' code uses, and nothing more; each form is
shown next to the Python you would write for it. [M0's key](00-why-a-model.md#examples) is a shorter version of
the same list, placed where the first program appears.

## Statements, values and comments

| Smalltalk | Python | Notes |
| --- | --- | --- |
| `x := 3.` | `x = 3` | `:=` assigns; a period ends each statement. |
| `"a comment"` | `# a comment` | Double quotes make a comment, never a string. |
| `'ann'` | `"ann"` | Single quotes make a string; `'it''s'` doubles the quote inside. |
| `#label` | `"label"` used as a name | A symbol: a unique, interned name. `#(#method 'erp_crm')` holds a symbol and a string. |
| `#('base' 'erp_model')` | `("base", "erp_model")` | A literal array: its elements are written out, with no commas. |
| `{ a. b + 1 }` | `(a, b + 1)` | A brace array: each element is an expression, and periods separate them. |
| `'k' -> v` | `("k", v)` | A pair (an association), as in `{ 'currency' -> 'EUR' }`. |
| `nil`, `true`, `false` | `None`, `True`, `False` | |

## Messages: everything is a call

A Smalltalk program does one thing: it sends messages to objects. The name of a message, such as `title` or
`from:via:`, is its **selector**. There are three shapes of message.

- **Unary**: a name with no argument. `deal title` sends `title` to `deal`; read it as `deal.title` or
  `deal.title()`. `registry key printNl` sends `key` to `registry`, then `printNl` to the answer:
  `print(registry.key)`.
- **Binary**: an operator. `a + b`, `a = b` (equality), `a , b` (joins two strings or arrays, Python's
  `a + b`), `a < b`.
- **Keyword**: one or more keywords, each ending with a colon and followed by an argument. `dict at: 'meaning'`
  is `dict["meaning"]`. When a message has several keywords, **they are one message, not several**:
  `view from: ann via: 'opportunities'` is a single call of the message `from:via:` with two arguments,
  roughly `view.from_via(ann, "opportunities")`. Likewise `PBRegistry build: names from: directory` is one call
  of `build:from:`.

Unary messages bind first, then binary, then keyword; parentheses change the order, as in Python.
`(registry chainOf: 'erp.Opportunity') collect: [:link | link module]` sends `chainOf:` first, then
`collect:` to its answer.

## Blocks: Python's lambda

`[:link | link module]` is a block, a piece of code with parameters: Python's `lambda link: link.module`.
The names before the bar are the parameters, each written with a colon in front; the expressions after the bar
are the body, and the block answers the value of the last one. `[:this :factor | this number * factor]` takes
two arguments. A block with no parameter is written `[ ... ]`. A block runs when it is sent `value`, `value: x`
or `value: x value: y`, by the number of its parameters: Python's `f()`, `f(x)` and `f(x, y)`. So a program that
keeps a block in a variable, `sumOf := [:question :term | ...]`, calls it as `sumOf value: lines value: term`.

Blocks are how Smalltalk writes loops and filters: `deals select: [:d | d amount > 0]` keeps what the block
accepts (`[d for d in deals if d.amount > 0]`), `collect:` maps (`[f(d) for d in deals]`), `detect:` finds
the first (`next(d for d in deals if ...)`), `allSatisfy:` and `anySatisfy:` are `all` and `any`.

## Words from Smalltalk the pages use

The concept guide compares the model with what a Smalltalker knows, in these words:

- A **class** describes a sort of object, as in Python; a **method** is a function defined in a class.
- A **sender** of a message is the code that sends it: "every sender sees the change" means every place that
  calls the method.
- An **instance variable** is a field each object of a class holds, Python's `self.x`.
- A **setter** is a method that only assigns an instance variable, Python's `def set_x(self, v): self.x = v`.
- A **back pointer** is an instance variable that points back at the object holding this one, such as a
  deal's `owner` beside the user's list of deals: two fields that state one link, kept in step by hand.

## Methods, return and the class side

`^ value` returns `value` from a method: Python's `return value`. A method without `^` returns its receiver.

The programs and modules define classes in protoST's script syntax:

```text
PBModule subclass: #ErpLabelsModule.
ErpLabelsModule class >> moduleName  ^ 'erp_labels'.
```

The first line creates a class named `ErpLabelsModule`, a subclass of `PBModule` (`#ErpLabelsModule` is the
new class's name, a symbol). The second adds a method `moduleName` to the **class side**: a method of the class
itself, not of its instances, as a Python `@classmethod`. `X class >> m` means "on the class side of `X`, the
method `m`", and what follows it is the method's body: here `^ 'erp_labels'`, so `ErpLabelsModule moduleName`
answers `'erp_labels'`. `X >> m`, without `class`, adds an instance method. Other Smalltalk dialects write the
same thing in a class browser or a file-in.

A module of chapter M8 is written this way, all on the class side: its name, the modules it depends on and its
extensions, each a class whose class-side methods are the definitions it adds. M8 explains what those are.

## The checks the chapters use

Each program checks what it prints with a small helper, `examples/tutorial/_lesson.st`, held in the variable
`lesson`:

| Smalltalk | Python |
| --- | --- |
| `lesson check: 'what' is: actual equals: expected` | `assert actual == expected, "what"` |
| `lesson check: 'what' isTrue: aBoolean` | `assert aBoolean, "what"` |
| `lesson check: 'what' signals: AnError containing: 'text' during: [ ... ]` | `with pytest.raises(AnError) as e: ...`, then `assert "text" in str(e.value)` |

Each is one keyword message: `check:is:equals:` with three arguments, and so on. The string is the check's
name, printed when it fails. A program ends with `lesson finish`, which prints `<label> ok (N checks)` when every
check held.

## Two other lines you will meet

- `Import from: 'protobase'.` loads protoBaseST; `Import from: 'protobase/modules/erp_crm'.` loads the Smalltalk
  code of the module `erp_crm`. Python's `import`.
- `displayNl` prints a value as text, `printNl` prints it as code (a string with its quotes): both are Python's
  `print`, the second closer to `print(repr(x))`.
