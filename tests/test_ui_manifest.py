"""Check module dependencies and the client registration boundary."""
from pathlib import Path
import re

from lupa.lua51 import LuaRuntime

from hud_loader import FILES, ROOT, load_layout

assert FILES[:4] == ["Catalog.lua", "EchoLedger.lua", "Live.lua", "Layout.lua"]
assert FILES[4] == "UI/Core.lua" and FILES[-1] == "UI/Bootstrap.lua"
exports = set()
for relative in FILES[4:]:
    source = (ROOT / relative).read_text(encoding="utf-8")
    assert source.startswith(f'EchoLedgerModule("{Path(relative).stem}", function(UI,shared)')
    imports = re.findall(r"^local \w+=shared\.(\w+)$", source, re.M)
    missing = set(imports) - exports
    assert not missing, (relative, "missing or late exports", missing)
    exports.update(re.findall(r"^shared\.(\w+)=\w+$", source, re.M))

vm = LuaRuntime()
vm.execute("""
queue={}
function EchoLedgerOnReady(fn) queue[#queue+1]=fn end
function CreateFrame() error("Frame created before SavedVariables") end
""")
load_layout(vm)
assert len(vm.globals().queue) == len(FILES[4:]) + 1  # quest guard plus one callback per module
vm.execute("""
assert(not EchoLedgerModule and not UI and not shared)
assert(not EchoLedgerOpenQuickBind)
""")
print("Checked deferred registration and imports for", len(FILES[4:]), "HUD modules")
