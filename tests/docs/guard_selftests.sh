#!/usr/bin/env bash
# The documentation guards' own tests. Each case builds a small repository root in a temporary directory
# and runs a guard on it; the guard must fail (naming the line or file given) or pass, as the case says.
#
# tests/docs/model_glossary_order.sh (its optional argument is the root to check):
#   - a glossary term used, before the chapter that teaches it, inside a "> " blockquote, wrapped across
#     the quote's lines, fails; so does one inside a "- " list item (alone, inside a blockquote, or
#     wrapped onto the item's continuation line);
#   - the same term inside inline code (one or more backticks) or inside a fence (``` or ~~~, at the
#     margin, indented under a list item, or inside a blockquote) does not fail;
#   - two list items next to each other do not join into one term across their boundary;
#   - a glossary-ok escape works inside a blockquote, and one written inside inline code is not an escape.
# tests/docs/tutorial_chapters_sync.sh (its optional argument is the root to check):
#   - a pending model chapter may name a .sh or .py program that carries no Smalltalk guard lines
#     (rule 4 applies to .st programs only), while a .st program without them still fails.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
command -v python3 >/dev/null 2>&1 || { echo "FAIL: python3 not found, the guard self-tests cannot run"; exit 1; }
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
failures=0
checks=0
n=0

# ---- the glossary guard -------------------------------------------------------------------------------------------
# A root with a glossary of one term, "sample term", taught in M1, and a chapter M1 that uses it (rule 3).
glossary_root() {
    local root="$TMP/g$n"
    mkdir -p "$root/docs/tutorial/model"
    cat > "$root/docs/tutorial/model/glossary.md" <<'EOF'
# Glossary

| Term | Plain definition | Taught in | Smalltalk analogue |
| --- | --- | --- | --- |
| sample term / sample terms | A term of the self-test. | M1 | no analogue |
EOF
    printf '# M1\n\nThe sample term is taught here.\n' > "$root/docs/tutorial/model/01-taught.md"
    echo "$root"
}

# glossary_case LABEL EXPECT(fail|pass) TEXT M0_BODY: TEXT is what a failing run must print.
glossary_case() {
    local label="$1" expect="$2" text="$3" body="$4" root out status
    n=$((n + 1)); checks=$((checks + 1))
    root="$(glossary_root)"
    printf '%s\n' "$body" > "$root/docs/tutorial/model/00-early.md"
    out="$("$HERE/model_glossary_order.sh" "$root" 2>&1)"; status=$?
    if [[ $expect == fail ]]; then
        if [[ $status -eq 0 ]]; then
            echo "FAIL: glossary guard, $label: expected a failure, got a pass: $out"; failures=$((failures + 1))
        elif [[ $out != *"$text"* ]]; then
            echo "FAIL: glossary guard, $label: the failure does not name '$text': $out"; failures=$((failures + 1))
        fi
    elif [[ $status -ne 0 ]]; then
        echo "FAIL: glossary guard, $label: expected a pass, got exit $status: $out"; failures=$((failures + 1))
    fi
}

glossary_case "control: the term in plain prose" fail '00-early.md:3: "sample term" is taught in M1' \
'# M0

A sample term in prose.'

glossary_case "blockquote, wrapped across the quote's lines" fail '00-early.md:3: "sample term" is taught in M1' \
'# M0

> **Status:** this quotes a sample
> term before its chapter.'

glossary_case "list item" fail '00-early.md:4: "sample term" is taught in M1' \
'# M0

- A first item.
- A sample term in a second item.'

glossary_case "list item, wrapped onto its continuation line" fail '00-early.md:3: "sample term" is taught in M1' \
'# M0

- The item names a sample
  term on its second line.'

glossary_case "list item inside a blockquote, wrapped" fail '00-early.md:3: "sample term" is taught in M1' \
'# M0

> - A quoted item names a sample
>   term on its second line.'

glossary_case "numbered list item inside a blockquote, wrapped" fail '00-early.md:4: "sample term" is taught in M1' \
'# M0

> 1. A first step.
> 2. A second step names a sample
>    term on its second line.'

glossary_case "two list items do not join across their boundary" pass '' \
'# M0

- An item that ends with sample
- term starts the next item, which is another sentence.'

glossary_case "inline code, single and double backticks" pass '' \
'# M0

Code: `sample term` and ``a `sample term` b``, and a quoted `sample term`.

> In a quote: `sample term`.

- In an item: ``sample term``.'

glossary_case "fences at the margin, under a list item and inside a blockquote" pass '' \
'# M0

```smalltalk
sample term
```

~~~
sample term
~~~

- An item with code:

  ```smalltalk
  sample term
  ```

> A quote with code:
>
> ```smalltalk
> sample term
> ```

````markdown
```
sample term
```
````

After the fences, plain prose again.'

glossary_case "a blockquoted fence closes: prose after it is checked" fail '00-early.md:9: "sample term" is taught in M1' \
'# M0

> ```smalltalk
> code
> ```

Plain prose.

A sample term after the quoted fence.'

glossary_case "an escape inside a blockquote exempts its paragraph" pass '' \
'# M0

> <!-- glossary-ok: sample term -->
> The ordinary words sample
> term, meant plainly.'

glossary_case "an escape written inside inline code is code, not an escape" fail '00-early.md:3: "sample term" is taught in M1' \
'# M0

Write `<!-- glossary-ok: sample term -->` to exempt a sample term.'

# ---- the chapter sync guard ---------------------------------------------------------------------------------------
GUARD_LINES='"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."
'"'"'SKIP: pending phase 3'"'"' displayNl.
Smalltalk exit: 0.'

# A root with one tutorial chapter, docs/queries.md and one pending model chapter naming PROGRAMS (paths under
# examples/model/); each program's text is written by the caller.
sync_root() {
    local root="$TMP/s$n"
    mkdir -p "$root/docs/tutorial/model" "$root/examples/tutorial" "$root/examples/queries" "$root/examples/model"
    printf '# 01\n\n<!-- example: examples/tutorial/01_one.st -->\n' > "$root/docs/tutorial/01-one.md"
    printf '"EXPECT: one"\n' > "$root/examples/tutorial/01_one.st"
    printf '# Queries\n\n<!-- example: examples/queries/q.st -->\n' > "$root/docs/queries.md"
    printf '"EXPECT: q"\n' > "$root/examples/queries/q.st"
    echo "$root"
}

# sync_case LABEL EXPECT(fail|pass) TEXT ST_HAS_GUARD(yes|no) EXTRA_PROGRAM
sync_case() {
    local label="$1" expect="$2" text="$3" guarded="$4" extra="$5" root out status chapter
    n=$((n + 1)); checks=$((checks + 1))
    root="$(sync_root)"
    if [[ $guarded == yes ]]; then
        printf '"EXPECT: m03_1 ok (1 checks)"\n%s\n' "$GUARD_LINES" > "$root/examples/model/03_x_1_simple.st"
    else
        printf '"EXPECT: m03_1 ok (1 checks)"\n"A program."\n' > "$root/examples/model/03_x_1_simple.st"
    fi
    chapter='# M3

<!-- pending: phase 3 (protoBaseST 0.5.0); the programs of this chapter skip until then -->

<!-- example: examples/model/03_x_1_simple.st -->'
    if [[ -n $extra ]]; then
        case "$extra" in
            *.sh) printf '#!/usr/bin/env bash\n# A demo script.\nexit 0\n' > "$root/examples/model/$extra" ;;
            *.py) printf '"""A demo script."""\nprint("demo")\n' > "$root/examples/model/$extra" ;;
        esac
        chapter="$chapter
<!-- example: examples/model/$extra -->"
    fi
    printf '%s\n' "$chapter" > "$root/docs/tutorial/model/03-x.md"
    out="$(env -u PROTOBASE_REPO PROTOBASE_REPO_EXPLICIT= "$HERE/tutorial_chapters_sync.sh" "$root" 2>&1)"; status=$?
    if [[ $expect == fail ]]; then
        if [[ $status -eq 0 ]]; then
            echo "FAIL: sync guard, $label: expected a failure, got a pass: $out"; failures=$((failures + 1))
        elif [[ $out != *"$text"* ]]; then
            echo "FAIL: sync guard, $label: the failure does not name '$text': $out"; failures=$((failures + 1))
        fi
    elif [[ $status -ne 0 ]]; then
        echo "FAIL: sync guard, $label: expected a pass, got exit $status: $out"; failures=$((failures + 1))
    fi
}

sync_case "control: a guarded .st program alone" pass '' yes ''
sync_case "a .sh program without Smalltalk guard lines" pass '' yes 03_x_demo.sh
sync_case "a .py program without Smalltalk guard lines" pass '' yes 03_x_demo.py
sync_case "a .st program without the guard lines still fails" fail \
    'examples/model/03_x_1_simple.st is named by the pending chapter docs/tutorial/model/03-x.md but lacks the guard lines 2-4' no 03_x_demo.sh

if [[ $failures -ne 0 ]]; then
    echo "FAIL: $failures of $checks guard self-test cases"; exit 1
fi
echo "guard self-tests: $checks cases, the glossary order guard and the chapter sync guard"
