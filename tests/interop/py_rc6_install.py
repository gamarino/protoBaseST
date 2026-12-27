"""proto_db v2.0.0rc6's side of st_install_to_py.sh (phase 5, Task 7): installs of rc6's plain fixture modules
(tests/unit/registry_modules/reg7_*.py at the tag, imported by their top-level names: the caller's PYTHONPATH holds
that directory, so the modules mapping is the default one).

Usage: python py_rc6_install.py write <space>            a new space: reg7_crm installed, then a record 'lead' whose
                                                         parents are (the catalog object of reg7.Lead,)
       python py_rc6_install.py extend <space> <name>    installs <name> on top of the space
       python py_rc6_install.py check <space> <names...> the installed list is <names...>, every reg7 catalog object
                                                         is a DBObject whose parents are its own name, and 'lead'
                                                         reads stage 'new', role 'contact' and kind 'partner'

       python py_rc6_install.py semantic-install <space>  installs erp_model (a module with semantic declarations,
                                                         the tutorial's) into the database 'db': rc6 writes the
                                                         semantic catalog (PYTHONPATH holds the tutorial modules)
       python py_rc6_install.py semantic-write <space> <names...>  a new space: rc6 installs each of <names...> (modules
                                                         with semantic declarations; PYTHONPATH holds the tutorial's
                                                         and the kit's modules) in a transaction of its own
       python py_rc6_install.py semantic-check <space> <names...>  the installed list is <names...> and rc6's
                                                         semantic session over a new transaction reads the catalog
                                                         (store.py:558 refuses a list the catalog does not cover)

Prints 'rc6 install ok' when every check holds; each failed check is printed, exit 1.
"""
import sys

from proto_db import FileStorage, ObjectSpace
from proto_db import DBObject

FAILURES = []


def check(label, actual, expected):
    if actual != expected:
        FAILURES.append(f"{label}: expected {expected!r}, got {actual!r}")


def main(mode, directory, rest):
    space = ObjectSpace(FileStorage(directory))
    try:
        if mode == "write":
            db = space.new_database("db")
            with db.new_transaction() as tr:
                tr.install_module("reg7_crm")
            with db.new_transaction() as tr:
                tr.set_root_object("lead", tr.new_object(parents=(tr.catalog_object("reg7.Lead"),), name="ada"))
        elif mode == "extend":
            db = space.open_database("db")
            with db.new_transaction() as tr:
                tr.install_module(rest[0])
        elif mode == "check":
            db = space.open_database("db")
            with db.new_transaction() as tr:
                check("the installed list", tr.installed_modules(), tuple(rest))
                for name in sorted(n for n in tr._objects.get_at("__catalog").names() if n != "base"):
                    obj = tr.catalog_object(name)
                    check(f"the catalog object of {name}", (isinstance(obj, DBObject), tuple(obj.parents)),
                          (True, (name,)))
                lead = tr.get_root_object("lead")
                check("the lead record", (lead.name, lead.stage, lead.role, lead.kind),
                      ("ada", "new", "contact", "partner"))
        elif mode == "semantic-write":
            db = space.new_database("db")
            for name in rest:
                db.run(lambda tr, name=name: tr.install_module(name))
        elif mode == "semantic-install":
            db = space.open_database("db")
            db.run(lambda tr: tr.install_module("erp_model"))
        elif mode == "semantic-check":
            from proto_db.semantic import semantic
            db = space.open_database("db")
            tr = db.new_transaction()
            try:
                check("the installed list", tr.installed_modules(), tuple(rest))
                catalog = semantic(tr).catalog()
                check("rc6's semantic catalog lists the modules", tuple(sorted(catalog["module_set"])),
                      tuple(sorted(rest)))
            finally:
                tr.abort()
        else:
            sys.exit(f"unknown mode {mode}")
    finally:
        space.close()


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
    for failure in FAILURES:
        print(f"FAIL: {failure}")
    if FAILURES:
        sys.exit(1)
    print("rc6 install ok")
