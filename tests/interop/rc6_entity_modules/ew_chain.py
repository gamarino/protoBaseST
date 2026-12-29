"""The registry modules ``ew_chain_<k>`` (k >= 1, no dependencies, no declaration) of the refusal audit of phase 5,
Task 19 (fix round 1). Importing this module registers a finder that makes the Python module ``ew_chain_<k>`` for
every k on demand; its import-time code declares the registry module ``ew_chain_<k>`` and then calls ``HOOK(k)``
when a case set one (``arm``). The case's hook has another process install ``ew_chain_<k+1>``: every import round of
a commit then meets an install this process has not imported, deterministically, until rc6 refuses the commit after
``_IMPORT_ROUNDS`` rounds (transactions.py:4348). The Smalltalk version is in tests/fixtures/modules/entity_fixtures.st
(EwChainModule: the module class's compilation is the counterpart of the import)."""
import importlib.abc
import importlib.util
import re
import sys

HOOK = None
_NAME = re.compile(r"ew_chain_([1-9][0-9]*)\Z")


def arm(hook) -> None:
    """Set the hook every later import of an ``ew_chain_<k>`` calls with k (None: none)."""
    global HOOK
    HOOK = hook


def imported(k: int) -> None:
    """Called by the import-time code of ``ew_chain_<k>``, after its declaration."""
    if HOOK is not None:
        HOOK(k)


class _Loader(importlib.abc.Loader):
    def create_module(self, spec):
        return None

    def exec_module(self, module):
        k = int(_NAME.match(module.__name__).group(1))
        exec(f"from proto_db.registry import module\nmodule({module.__name__!r})\n"
             f"import ew_chain\new_chain.imported({k})\n", module.__dict__)


class _Finder(importlib.abc.MetaPathFinder):
    def find_spec(self, fullname, path, target=None):
        if _NAME.match(fullname) is None:
            return None
        return importlib.util.spec_from_loader(fullname, _Loader())


if not any(isinstance(each, _Finder) for each in sys.meta_path):
    sys.meta_path.append(_Finder())
