# Maintenance and testing

## Code map

WoW reads [EchoLedger.toc](EchoLedger/EchoLedger.toc) in order. The client also loads [Bindings.xml](EchoLedger/Bindings.xml) for the next-enemy, stock switch and quick-bind commands.

| File | Responsibility |
| --- | --- |
| [Catalog.lua](EchoLedger/Catalog.lua) | Talent IDs, tree positions, passive ranks and the compact offline boss index. |
| [EchoLedger.lua](EchoLedger/EchoLedger.lua) | Reads learned talents, validates position and class, and writes the manual `EchoLedgerSnapshot`. |
| [Live.lua](EchoLedger/Live.lua) | Owns combat events, Echo ownership, proc counts, threat samples, fight summaries, status commands and Rogue card scores. |
| [Layout.lua](EchoLedger/Layout.lua) | Quest guard and deferred UI registration. |
| [UI modules](EchoLedger/UI) | [Module map and diagrams](docs/ARCHITECTURE.md) and [runtime contracts](docs/API.md). |

**HUD artwork.** Run `python -B tools/build_media.py` with Pillow 11.3.0 to regenerate the checked-in textures. Controls uses 128 px cells in atlas order gear, help, close, reset, minus, plus. Keep the two unused cells transparent. Prism and Aurora are neutral 512 × 64 bar fills tinted by the HUD. Only the TGA files ship with the addon. Test both textures and glyph hover after a full client restart.

**Data flow.** The combat driver maintains a current fight and records a summary once when combat ends or the player leaves the world. `EchoLedgerRecordMeter` merges display totals. The meter's reset baseline is separate from the archive so an in-combat reset counts only subsequent events. `EchoLedgerFights.meter` holds the character's HUD configuration. Preserve existing rows and provide defaults when changing saved fields.

**Echo state.** Loaded and locked lists must both be readable before replacing the previous snapshot. A duplicate spell ID keeps the larger stack count. Notifications, visible offers and preview ranks do not grant ownership. The Rogue advisor reads learned talents and the live loadout. `/echolive` is read-only status. There is no desktop transport.

**Dungeon state.** EbonAPI decoder 1293 supplies boss and reward snapshots. `UI.watchRun` subscribes and requests current data on entry. `UI.drawRun` manages the quest slot and reward cells. `UI.runTick` handles pending cache data and native frame placement outside lockdown. Keep the original frame restorable. The mouse wheel pages one shared boss preview. Read the Adventure Journal tables without changing its filters or opening the journal.

## Development environment

Run from the project root using Python 3.11 or newer. The Lua tests use Lupa's Lua 5.1 runtime. Only installed-client tests require mpyq. The game itself needs neither package.

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
.\.venv\Scripts\python.exe tools/check.py
.\.venv\Scripts\python.exe tools/check.py --client --package
```

The runner starts each test file in an isolated Python process because suites share mutable mock WoW frames and globals through imports. It disables Python bytecode output. Use `--client` with the installed client at `%USERPROFILE%\AppData\Local\ebonhold` or set `$env:EBONHOLD_DIR` to its root. The optional checks read the quest renderer and generated journal from `Data\patch-4.MPQ`. They never modify game archives.

Use `--package` to build `dist/EchoLedger-Addon.zip` after a successful run. The runner validates the binding XML and the manifest's files, then checks the ZIP contents against source. The build does not install or overwrite live files. The ZIP is generated output and can be rebuilt after a clean checkout.

Run `python -B -X utf8 tests/test_long_session.py` to simulate one hour of polling 40 unchanged Echoes, 50,000 unrelated aura removals and a delayed cooldown at 240 FPS. The allocation counter measures cumulative temporary allocations with garbage collection paused during polling. It does not measure retained client memory or gameplay FPS. The test also checks missing spell names, in-place ownership changes and invalid partial data. `test_meter_history.py` checks post-combat scrolling, new fight totals and source replacement.

For a focused check run `python -B -X utf8 tests/test_backend.py` or `python -B -X utf8 tests/test_dungeon_tracker.py`. The latter checks all published fallback rows. The nameplate performance test exercises a pool of 40 frames and retained fight data separately. The meter history test simulates 1,000 saved sources. It counts row text writes, row anchor changes, stat text writes, large sorts and temporary KiB allocated during 100 display cycles. It also checks each visible rank against a full sort. These allocation measurements use a paused garbage collector in the simulator only.

**Meter invalidation.** Periodic refreshes compare the active fight and selected tab counter. Damage uses hits, healing and incoming damage count support events, and procs count tracked triggers. Increment the relevant counter when adding new event paths. Threat remains sampled. A reset invalidates saved rankings. Finishing a fight increments the saved fight count. Direct controls and layout changes request a full display refresh. Avoid modifying saved row objects while composing a live view. Timings are simulated and cannot establish the cause of an in-game stall.

## Refreshing the fallback loot index

1. Obtain matching `bosses.json` and `items-index.json` exports from the [Project Ebonhold database](https://www.project-ebonhold.com/support/database/bosses) using its current asset version. Keep downloads outside this project.
2. Run `python tools/import_boss_loot.py <bosses-file> <items-index-file> <version>`. This replaces the generated section of Catalog.lua and retains the preceding talent data.
3. Review the counts, shared boss names and a few known bosses. Update the snapshot assertions in `tests/test_dungeon_tracker.py` only after confirming any data changes. Rerun the suite and package.

The included snapshot uses version `31bd06d30e83`. It covers 426 encounters with 7,891 drop entries and 11 empty lists. Each record stores item quality, icon name, display name and listed chance. Only the hovered boss is unpacked. Do not copy client archives or local character data into a release.

## Combat data checks

Use `EchoLedgerCombatLog()` for the active history. The default session table stays outside SavedVariables and contains no serialized fight strings. Only `saveCombat == true` selects the character archive. The preference is separate from visual presets. Verify both modes with `tests/test_session_meter.py`. Use `tests/test_graph_party.py` for graph conservation, roster changes, summons and long idle periods.

## In-game release checks

- Back up existing addon files and the character's saved data. Check both a fresh character and an existing profile.
- Open the editor, change a scale, cancel, then apply a second change and reload. Confirm preset isolation across characters.
- Enter combat. Check damage, healing, taken, threat and procs, including pet or totem damage. Reset the live meter once and verify the report survives. Enable Save to disk, complete another fight, reload and verify that fight is archived.
- Enter and exit a dungeon. Verify quest replacement, rewards, boss hover, scrolling, the finder eye menu and restoration of the quest list. Test both a fresh entry and a reload inside the instance.
- Check normal hover and Shift-hover, chat links, pinned items, bag resizing, targeting and action clicks. Check `/echoactions` after combat.
- During a long session compare `/ledger mem`, `/ledger lag` and `/ledger perf`. The timing probe measures the HUD update path. It cannot attribute all client rendering or other addons' work.
