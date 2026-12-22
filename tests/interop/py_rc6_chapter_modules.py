"""The two registry modules proto_db v2.0.0rc6's tutorial chapter scripts declare inside the script, written as module
files a proto_db process can import (plan phase 3, Task 22; the Task 17 review's M1 carry).

    py_rc6_chapter_modules.py ROOT OUTDIR

ROOT is a directory holding rc6's examples/ at the pinned commit (the rc6 venv's protobase checkout, which env_rc6.sh
checks against setup_venv_rc6.sh's TAG_COMMIT). Each chapter script holds its module's text as one module-level
string constant, which the script writes into a temporary directory and imports by name:

    library_model   examples/tutorial/semantic/01a_your_first_model.py, the constant LIBRARY_MODEL
    erp_priced      examples/tutorial/semantic/08_one_question_one_tree.py, the constant PRICED

The constant is read with the ast module, never by running the script: exactly one module-level assignment of a
string literal to that name must exist, or the script fails (exit 1). Its text is written, unchanged, to
OUTDIR/<module>.py (OUTDIR must exist and hold neither file), so that a process with OUTDIR on its sys.path imports
the module by its registry name, as the chapter's own process does. Prints one line per module: '<module>: <file>
<constant>, N bytes'.

The resolution harnesses (rc6_corpus_resolution.sh, rc6_corpus_module_items.sh, rc6_corpus_implicit_parents.sh) put
OUTDIR on the proto_db side's PYTHONPATH, and protoBaseST's side loads the Smalltalk test fixtures of the same two
modules (tests/fixtures/modules; gate answer Q4, decision P3-30): both sides hold the two modules, and
rc6_corpus_modules.tsv names their fixtures as their Smalltalk versions.
"""
import ast
import os
import sys

CHAPTER_MODULES = {
    "library_model": ("examples/tutorial/semantic/01a_your_first_model.py", "LIBRARY_MODEL"),
    "erp_priced": ("examples/tutorial/semantic/08_one_question_one_tree.py", "PRICED"),
}


def module_text(root: str, path: str, constant: str) -> str:
    """The string literal the script at ROOT/path assigns, once and at module level, to ``constant``."""
    with open(os.path.join(root, path), encoding="utf-8") as f:
        tree = ast.parse(f.read(), filename=path)
    found = [node.value.value for node in tree.body
             if isinstance(node, ast.Assign) and len(node.targets) == 1
             and isinstance(node.targets[0], ast.Name) and node.targets[0].id == constant
             and isinstance(node.value, ast.Constant) and isinstance(node.value.value, str)]
    if len(found) != 1:
        raise SystemExit(f"py_rc6_chapter_modules: {path} assigns a string literal to {constant} "
                         f"{len(found)} times at module level, not once")
    return found[0]


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("usage: py_rc6_chapter_modules.py ROOT OUTDIR")
    root, outdir = sys.argv[1:3]
    if not os.path.isdir(outdir):
        raise SystemExit(f"py_rc6_chapter_modules: {outdir} is not a directory")
    for name, (path, constant) in CHAPTER_MODULES.items():
        text = module_text(root, path, constant)
        target = os.path.join(outdir, name + ".py")
        with open(target, "x", encoding="utf-8") as f:
            f.write(text)
        print(f"{name}: {path} {constant}, {len(text.encode('utf-8'))} bytes")


if __name__ == "__main__":
    main()
