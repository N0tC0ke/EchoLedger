# Contributing to Echo Ledger

Start with [setup and testing](DEVELOPMENT.md), [module ownership](docs/ARCHITECTURE.md) and [the client API](docs/API.md). The same checks apply whether you edit by hand or with an assistant.

## A small change from start to finish

For a new inventory option, search for a related label in UI/Settings.lua. Follow its field to UI/Defaults.lua and UI/Inventory.lua. Supply a fallback for existing profiles. Test an old profile, the new default, the changed value and cancellation of an unsaved draft. Update the player instructions if the option changes a workflow.

Use four spaces for new Lua blocks, local functions for private behavior and early returns for unavailable APIs. Match existing names and avoid global helpers. Keep module names and manifest paths case-exact. If adding a module, register it once, add it to the manifest in dependency order and update the module map.

## Performance and safety

- Refresh on relevant events. Coalesce bursts. Gate remaining timers by visibility and stop inactive animations.
- Reuse textures and rows. Cap caches and release obsolete unit references. Keep event handlers free of unbounded history scans.
- Exercise tests/test_long_session.py, tests/test_meter_allocations.py and tests/test_plate_perf.py for hot paths. Include before/after counts when changing their budgets. Explain any threshold changes.
- Run `python -B -X utf8 tools/check.py --package`. GitHub runs this on pushes and pull requests. The client-only suite requires local assets and runs separately with `--client`.
- For client changes, restart with the complete addon folder. Check login, reload, combat entry/exit, layout Apply/Cancel and switching to stock and back. Verify the affected interaction on a real character when possible.

## Pull requests

Include the issue, steps to reproduce, expected result, tests and any manual checks still pending. Crop personal data from screenshots. Keep generated archives, client assets and user profiles out of ordinary changes. Use synthetic fixtures. For distribution updates, copy the verified package to release/EchoLedger.zip and update the version and changelog together.
