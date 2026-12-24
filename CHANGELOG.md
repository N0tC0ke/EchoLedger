# Echo Ledger 2.0.0

**Echo Ledger 2.0.0** for Project Ebonhold · WoW 3.3.5a · Interface 30300 · C0ke

Download **EchoLedger-v2.0.0.zip** from Assets. Close WoW, extract the EchoLedger folder into `Interface\AddOns`, then restart the client once for the new class layout settings. Keep your SavedVariables. Existing character layouts and archived fights carry over.

## Combat meter and reports

- Open **Echoes** to compare damage, procs and each Echo’s share of total damage. Click an Echo for a breakdown by triggering skill. **Back** or right-click returns to the list.
- Skill attribution is estimated. A single skill on the same target within 180 ms is a candidate. Ticks follow the recorded aura. Missing, ambiguous and older events stay **Unattributed**. The combat log supplies the damage amounts.
- Successful Echo casts take priority over cooldown, aura and direct-hit estimates. A tilde marks estimates. Periodic ticks alone do not add activations.
- Open **Elements** to compare damage schools and drill into spells, pets, totems and Echoes. Mixed-school hits count once. Optional color markers show schools on Damage rows.
- Review packs and bosses in **Report** or `/ledger report`. Compare up to 32 stages per fight across the last 30 reports. Clicking a row drafts a chat message for you to review before sending.
- Added dedicated meter settings, a quick reset and wrapping tabs for narrow panels. Resetting the meter preserves archived fights.

## HUD and controls

- Redesigned `/ledger` with searchable categories, grouped scrolling settings, dropdowns and quick access. Copy and paste styles, toggle tooltips per element and type an exact scale.
- Auto-align starts off. When enabled it snaps only the panel being dragged, with a 3 px gap at nearby edges. Hold Alt to bypass it.
- **Interface → HUD tools** brings together stock UI comparison, native HUD visibility, full layout preview and HUD checks. Save a preset before applying a full layout.
- **Controls → Class UI** offers ten class presets. Preview, move and size class elements on the HUD even on another class. Class layouts are shared across the account. Character HUD settings stay separate.
- Added hover keybinding for hotbars and class controls, custom macro buttons, pet commands, forms, stances, class buffs and three independent Shaman Call sets. Live actions require the appropriate class and learned abilities.
- Added a separate life bar with four fill directions, known shield amounts, clearer target danger labels and debuffs beneath the target. Updated minimap controls, mail and calendar indicators, party exit and dungeon exit controls.

## Inventory, chat and character windows

- Drag replacement bags onto slots 1–4 outside combat. Open inventory settings directly from the cog. Choose icon, list or detail views.
- Affixed items have full-slot highlights, search and status badges. Find them in Affix or Gear instead of Main. Favorites now follow the selected item ID without automatically pinning a whole food or item category.
- Added chat row themes, linked item styles and numbered channel shortcuts.
- Character, Spellbook, Talents and Echoes use the native windows by default. Optional Ledger views include gear and stat details, spell references, talent ranks, passive trees and Echo collection filters.

## Fixes and performance

- Fixed overlapping talent positions with class-aware lookups across 850 talents. Corrected short-fight DPS timing and reset accounting, including resets during combat.
- Reduced repeated meter sorting and idle class updates. Bounded recent event tracking and report history while preserving the fight archive.
- Fixed aura wrapping, buff visibility with the native HUD hidden, duplicate quest trackers, leftover boss loot rows, XP bar coloring and unintended movement of adjacent panels.
- Improved HUD restoration, minimap button handling and separation of native windows from custom controls.

**Compatibility** · Keep EbonAPI and ProjectEbonhold enabled. Boss detection and trigger matching depend on visible combat events. Older fights cannot supply missing per-skill or school data.

**ZIP SHA-256** · `48ea9e8122a4ce8cf40f66507b2a89abdb2ec9f60b609fe895a414b8418d14d1`

---

# Echo Ledger 1.0.0

First public release for Project Ebonhold, interface 30300. By **C0ke**.

## Included

- A live layout editor with per-character settings, named presets, snapping and docking.
- Combat meters for damage, healing, incoming damage, procs and threat.
- Configurable unit frames, action bars, class controls, buffs and enemy nameplates.
- A searchable inventory with favorites, item-type rules and vendor protection.
- Party and raid tools, chat, quests, minimap, dungeon rewards and boss loot previews.
- High-resolution control icons, Prism and Aurora bar textures, and performance diagnostics.

## Getting started

Extract **EchoLedger.zip** into the game's `Interface\AddOns` folder. Restart WoW, enable Echo Ledger and enter `/ledger`. Try `/ledger clean` outside combat to activate the replacement HUD. Use `/ledger restore` to bring back the original panels.

## Compatibility

Keep ProjectEbonhold and EbonAPI enabled for server-specific features. Available controls vary by class. A tilde marks estimated procs. Loot previews show listed drop chances and may differ from personal eligibility.
