"""Execute separate Lua chunks in client order, including deferred startup."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "EchoLedger"
FILES = [s.strip().replace("\\", "/") for s in
         (ROOT / "EchoLedger.toc").read_text(encoding="utf-8-sig").splitlines()
         if s.strip() and not s.lstrip().startswith("#")]


def load_addon(vm, start=0):
    for relative in FILES[start:]:
        vm.execute((ROOT / relative).read_text(encoding="utf-8-sig"),
                   "EchoLedger", name="@EchoLedger/" + relative)
    assert vm.globals().EchoLedgerModule is None


def load_layout(vm):
    load_addon(vm, FILES.index("Layout.lua"))
