# Runtime contracts

Target Lua 5.1 and interface 30300. These are the interfaces this addon consumes or exposes. Project Ebonhold extensions can be absent, delayed or different between patch versions. Check for the function and validate its result before use.

## Client and server

| Interface | Contract | Source |
| --- | --- | --- |
| ADDON_LOADED | Match the addon name before reading SavedVariables. Stock mode skips registered startup callbacks. | [EchoLedger.lua](../EchoLedger/EchoLedger.lua) |
| EbonAPI.State.WatchEchoes() | Request updates when available. An offer alone never grants ownership. | [Live.lua](../EchoLedger/Live.lua) |
| SERVER_PERKS | Subscribe once. Consume owned and locked arrays together. Reconcile every minute when subscribed and retain the original one-second fallback otherwise. | [Live.lua](../EchoLedger/Live.lua) |
| Portals.Open() | Cached list plus server map. Use the area's world bounds to project north and west onto map Y and X. Recheck availability after use. | [FieldData.lua](../EchoLedger/UI/FieldData.lua) |
| Decoders 511, 514, 516 and 1300 | Guard quotes with bag, slot, link and timeout. Convert slots with Affixes.ServerPosition. Verify the returned specialization index before updating. | [FieldData.lua](../EchoLedger/UI/FieldData.lua) |
| State.GetOwned(), State.GetLocked() | Read both lists. Each perks entry carries spellId and stack. Compare values because tables can change in place. Keep the highest stack for a repeated ID. | [Live.lua](../EchoLedger/Live.lua) |
| EbonAPI.Decoders.subscribe(1293, receive) | Receive instance snapshots. Retry registration when the provider arrives late. | [DungeonsAndMap.lua](../EchoLedger/UI/DungeonsAndMap.lua) |
| EbonAPI.Actions.RequestInstanceTracker | Request current instance state on entry when available. Keep journal browsing independent of the native window. | [DungeonsAndMap.lua](../EchoLedger/UI/DungeonsAndMap.lua) |
| COMBAT_LOG_EVENT_UNFILTERED | Use the legacy event arguments and GUIDs. Distinguish direct damage, pets, summons and extra Echo events. | [Live.lua](../EchoLedger/Live.lua) |

## Addon calls

| Call | Return or effect |
| --- | --- |
| EchoLedgerOnReady(fn) | Enqueues startup while the client loads files. Removed when the addon loads. |
| EchoLedgerModule(name, start) | Registers start(UI, shared) once. Exists only while the UI chunks load. |
| EchoLedgerTalentID(class, tree, row, col, link) | Resolves talent identity using link and class context. Grid coordinates alone can collide. |
| EchoLedgerCurrentFight() | Current fight or nil. Treat the returned live table as read-only. |
| EchoLedgerRateSeconds(seconds) | Positive duration or math.huge so a zero-length sample produces a zero rate. |
| EchoLedgerHUDValues() | Damage, healing, incoming damage and Echo damage per second, then owned stack count. |
| EchoLedgerPartyDPS(unit) | DPS, damage and stopped flag when the GUID has data. Otherwise no result. |
| EchoLedgerSwitch() | Checks lockdown and the pre-switch callback before toggling stock mode and reloading. |

## Storage and safety

EchoLedgerClassLayouts is account-wide. EchoLedgerSnapshot and EchoLedgerFights are per character. Preserve the keyed configuration fields and numeric archive rows together. Combat history defaults to session-only. A display reset must preserve prior saved fights. See [session tests](../tests/test_session_meter.py).

Use the existing secure buttons for actions. Only configure protected attributes, bindings and affected frames outside InCombatLockdown(). Queue deferred changes until PLAYER_REGEN_ENABLED and recheck current settings. Keep casts and item use tied to player clicks. Preserve the original UI restoration path and avoid intercepting unrelated frames. The Lua harness cannot certify taint, rendering or server behavior. Check those in the client.
