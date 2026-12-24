# Echo Ledger architecture

[Start here](../AGENTS.md) · [API contracts](API.md) · [Tests and generators](../DEVELOPMENT.md)

## Startup and dependencies

```mermaid
flowchart TD
    TOC[EchoLedger.toc] --> Catalog[Catalog.lua data]
    Catalog --> Loader[EchoLedger.lua readiness queue]
    Loader --> Live[Live.lua registers combat]
    Live --> Layout[Layout.lua registers guard and loader]
    Layout --> Modules[UI modules enqueue callbacks]
    Modules --> Ready{ADDON_LOADED for EchoLedger}
    Ready -->|Stock| Switch[Switch binding and slash command]
    Ready -->|Addon| Start[Initialize queued callbacks in order]
    Start --> Bootstrap[Bootstrap binds HUD events and commands]
```

Arrows above indicate load order. Each file is a separate Lua chunk. The final module removes the temporary EchoLedgerModule global after registration. The queued functions keep the same private UI and shared tables through closures. The simulation loader also supports immediate startup when the readiness queue is absent.

## Runtime data flow

```mermaid
flowchart LR
    Events[Combat log and unit events] --> Live[Live.lua]
    State[EbonAPI State] --> Live
    Live --> Combat[Current fight and party totals]
    Combat --> Views[Meter, Reports and Groups]
    Combat -->|Fight ends| Summary[Session history]
    Summary -->|Save to disk enabled| Archive[Saved fight rows]
    Decoder[Instance tracker 1293] --> Dungeon[DungeonsAndMap]
    Catalog[Catalog boss index] --> Dungeon
    Draft[Editor draft] -->|Preview| HUD[HUD widgets]
    Draft -->|Apply| Saved[Character configuration]
    Saved --> HUD
```

## Where to edit

Every name in the middle column refers to a file in [EchoLedger/UI](../EchoLedger/UI). The [manifest](../EchoLedger/EchoLedger.toc) is the authoritative dependency order.

| Change | Modules | First test in tests/ |
| --- | --- | --- |
| Common widgets, formatting, meter baseline | Core | test_meter_history.py |
| Meter tabs and graphs | Meter, Reports | test_graph_party.py |
| Defaults and option groups | Defaults, Settings | test_customization.py |
| Health, shields and unit controls | Units, QuestsAndVitals | test_player_shield.py |
| Totem calls and class controls | Totems, ClassHUD | test_call_sets.py |
| Buttons, row layout and bindings | ActionBars, HUDRows | test_quick_bind.py |
| Buffs and enemies | Auras, Nameplates | test_aura_layout.py |
| Snapping, movement and scaling | Placement, Editor, Editing | test_grid_drop.py |
| Native HUD visibility and restyling | NativeHUD, Skins | test_hud_isolation.py |
| Chat input, links and rendering | Chat, ChatView | test_modules.py |
| Shortcuts, records and menu tiles | Shortcuts, Menu | test_records.py |
| Character, spells and talent panes | Character, Spellbook, Trees | test_native_windows.py |
| Echoes and collection tabs | Collections | test_collections.py |
| Bags, pins, badges and sorting | Inventory | test_inventory_bindings.py |
| Minimap, dungeon bosses and loot | DungeonsAndMap | test_dungeon_tracker.py |
| Party and raid displays | Groups | test_graph_party.py |
| Home, profiles and editor controls | PresetsAndHome, EditorControls | test_ledger_home.py |
| Updates, diagnostics, slash commands | Runtime, Diagnostics, Bootstrap | test_switch.py |

## Adding a module

Use a filename that matches its registration name. Insert it after its dependencies and before Bootstrap. Keep mutable state in one place. For example, a small formatting helper can be exported once.

```lua
EchoLedgerModule("Labels", function(UI,shared)
    local function label(value)
        return tostring(value or 0)
    end
    shared.label=label
end)
```

Later modules can import it with `local label=shared.label`. Never read the current database into a module-level alias. A profile switch can replace it. Test registration with tests/test_ui_manifest.py and both startup modes with tests/test_switch.py.
