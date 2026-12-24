# Working on Echo Ledger

Echo Ledger is a Lua 5.1 addon for Project Ebonhold, interface 30300. Keep the addon self-contained. Python is for development only. Preserve C0ke as the addon author.

## Before editing

1. Read [the module map](docs/ARCHITECTURE.md) and [client contracts](docs/API.md). Follow EchoLedger/EchoLedger.toc in order. Layout.lua only registers the quest guard and the module loader.
2. Locate a behavior by searching for its visible label or event. Trace the setting from Defaults through Settings to its renderer. Search tests for the same term. Check the working tree for unrelated changes.
3. Reproduce the issue or describe the expected result in a focused test. Keep changes local. Avoid reformatting neighboring modules.

## Hard constraints

- Wait for SavedVariables. Stock mode must leave the HUD inactive. Preserve existing settings, pins, layouts and archived fights. Exercise old saves when changing defaults.
- Keep secure clicks user-driven. Defer protected frame or binding changes during combat. Respect player confirmation for destructive actions.
- Use local helpers and the existing UI table. Export immutable helpers at the end of their module and import only in later modules. Read replaceable values through shared at use time. Never cache shared.db before initialization.
- Reuse frames, avoid per-frame scans and bound history. Keep providers optional. Test missing and delayed data. Keep client files, private paths, credentials and SavedVariables out of commits.
- Keep generated sections of Catalog.lua intact unless updating their source data. See DEVELOPMENT.md for regeneration.

## Verification and delivery

From the repository root, install once with `python -m pip install -r requirements-dev.txt`. Run a focused file such as `python -B tests/test_switch.py`, then `python -B -X utf8 tools/check.py --package`. With a local client configured, add `--client`. Run `git diff --check`.

Report changed behavior, tests run, skipped client checks and manual steps. The build is dist/EchoLedger-Addon.zip. Only replace release/EchoLedger.zip for a requested distribution update. Ask before publishing or modifying a live installation unless the user already requested it.
